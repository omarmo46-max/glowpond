import { FROM, TO, fold } from './arabic';
import { PROFILE } from './core';
import { Controller, Get, Query, Req } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Db, dateRange, readable, str, viewer } from './core';

/** Public search. Postgres is enough at this size; Meilisearch can replace it behind the same route. */
@Controller('search')
@Throttle({ default: { limit: 30, ttl: 60000 } })
export class SearchApi {
  constructor(private db: Db) {}

  @Get()
  async search(@Req() r: any, @Query('q') q?: string, @Query('pond') pond?: string, @Query('from') from?: string, @Query('to') to?: string) {
    // Escape LIKE wildcards so they match as plain characters.
    const term = str(q, 50, 2).trim().replace(/[\\%_]/g, '\\$&');
    const has = { contains: term, mode: 'insensitive' as const };
    // Posts and replies match however the Arabic letters were typed. Names are Latin only.
    const folded = fold(term);
    const pattern = `%${folded}%`;
    const [postIds, commentIds] = folded
      ? (await Promise.all([
          this.db.$queryRaw<{ id: string }[]>`SELECT id FROM "Post" WHERE translate(lower(text), ${FROM}, ${TO}) LIKE ${pattern} ORDER BY "createdAt" DESC LIMIT 2000`,
          this.db.$queryRaw<{ id: string }[]>`SELECT id FROM "Comment" WHERE translate(lower(text), ${FROM}, ${TO}) LIKE ${pattern} ORDER BY "createdAt" DESC LIMIT 2000`,
        ])).map((rows) => rows.map((x) => x.id))
      : [[], []];
    const me = await viewer(this.db, r);
    // People on either side of a block do not find each other.
    const mine = me ? await this.db.user.findUnique({ where: { id: me }, select: { username: true } }) : null;
    const blocked = me ? (await this.db.block.findMany({ where: { blockerId: me } })).map((b) => b.blocked) : [];
    const blockers = mine ? (await this.db.block.findMany({ where: { blocked: mine.username } })).map((b) => b.blockerId) : [];
    const shown = { id: { notIn: blockers }, deleteAt: null, pausedAt: null, suspendedAt: null };
    const visible = await readable(this.db, me);
    const [posts, ponds, users, comments] = await Promise.all([
      this.db.post.findMany({
        where: { AND: [visible], removed: null, archivedAt: null, createdAt: dateRange(from, to), id: { in: postIds }, pondId: pond ? String(pond) : undefined, author: { ...shown, username: { notIn: blocked } } },
        orderBy: { createdAt: 'desc' }, take: 25, select: { id: true, pondId: true, text: true, author: { select: { username: true } } },
      }),
      this.db.pond.findMany({ where: { name: { ...has, not: PROFILE } }, take: 10, select: { name: true } }),
      this.db.user.findMany({ where: { ...shown, username: { ...has, notIn: blocked } }, take: 10, select: { username: true } }),
      this.db.comment.findMany({
        where: { deleted: false, id: { in: commentIds }, createdAt: dateRange(from, to), author: { ...shown, username: { notIn: blocked } },
          post: { AND: [visible], removed: null, archivedAt: null, pondId: pond ? String(pond) : undefined } },
        orderBy: { createdAt: 'desc' }, take: 25, select: { id: true, text: true, postId: true, author: { select: { username: true } }, post: { select: { pondId: true } } },
      }),
    ]);
    return { posts: posts.map((p) => ({ id: p.id, pond: p.pondId, text: p.text, author: p.author.username })),
      ponds: ponds.map((p) => p.name), users: users.map((u) => u.username),
      comments: comments.map((c) => ({ id: c.id, postId: c.postId, pond: c.post.pondId, text: c.text, author: c.author.username })) };
  }
}
