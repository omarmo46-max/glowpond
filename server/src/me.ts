import { BadRequestException, Body, Controller, Get, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, avatar, glowOf, readable, style, words } from './core';
import { imageName } from './media';

@Controller('me')
@UseGuards(Auth)
export class MeApi {
  constructor(private db: Db) {}

  @Get('week')
  async week(@Req() r: any) {
    const since = new Date(Date.now() - 7 * 864e5), now = new Date();
    const recent = { gte: since, lte: now };
    const [posts, comments, votes, top] = await Promise.all([
      this.db.post.count({ where: { authorId: r.userId, removed: null, createdAt: recent } }),
      this.db.comment.count({ where: { authorId: r.userId, deleted: false, createdAt: recent } }),
      this.db.comment.count({ where: { authorId: { not: r.userId }, deleted: false, createdAt: recent, post: { authorId: r.userId, removed: null } } }),
      this.db.post.findMany({
        where: { AND: [await readable(this.db, r.userId)], removed: null, archivedAt: null, createdAt: recent, author: { deleteAt: null, pausedAt: null, id: { not: r.userId },
          username: { notIn: (await this.db.block.findMany({ where: { blockerId: r.userId } })).map((x) => x.blocked) } },
          id: { notIn: (await this.db.hidden.findMany({ where: { userId: r.userId } })).map((x) => x.postId) },
          pondId: { in: (await this.db.membership.findMany({ where: { userId: r.userId, banned: false } })).map((m) => m.pondId) },
        },
        orderBy: { comments: { _count: 'desc' } }, take: 5,
        select: { id: true, pondId: true, text: true, author: { select: { username: true } }, _count: { select: { comments: true } } },
      }),
    ]);
    return { posts, comments, replies: votes, top };
  }

  @Post('avatar')
  async setAvatar(@Req() r: any, @Body() b: any) {
    await this.db.user.update({ where: { id: r.userId }, data: { avatar: avatar(b.avatar), photo: imageName(b.photo) } });
    return { ok: true };
  }

  @Post('style')
  async setStyle(@Req() r: any, @Body() b: any) {
    const data = style(b.nameFx, b.frame, await glowOf(this.db, r.userId));
    await this.db.user.update({ where: { id: r.userId }, data });
    return { ok: true };
  }

  @Get('scheduled')
  scheduled(@Req() r: any) {
    return this.db.post.findMany({ where: { authorId: r.userId, createdAt: { gt: new Date() } }, orderBy: { createdAt: 'asc' },
      select: { id: true, text: true, pondId: true, createdAt: true } });
  }

  @Post('scheduled/:id/cancel')
  async cancel(@Req() r: any, @Param('id') id: string) {
    await this.db.post.deleteMany({ where: { id, authorId: r.userId, createdAt: { gt: new Date() } } });
    return { ok: true };
  }

  @Get('archived')
  archived(@Req() r: any) {
    return this.db.post.findMany({ where: { authorId: r.userId, removed: null, archivedAt: { not: null } }, orderBy: { archivedAt: 'desc' }, take: 200,
      select: { id: true, text: true, pondId: true, createdAt: true } });
  }

  /** How many notices arrived since the inbox was last opened, for the bell. */
  @Get('notices/count')
  async unseen(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    return { count: await this.db.notice.count({ where: { userId: u.id, createdAt: u.noticesSeenAt ? { gt: u.noticesSeenAt } : undefined } }) };
  }

  @Get('notices')
  async notices(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    // A weekly summary notice, at most once in 7 days and only after some activity.
    if (!u.muted.includes('week') && !(u.quietUntil && u.quietUntil > new Date())) {
      const since = { gte: new Date(Date.now() - 7 * 864e5), lte: new Date() };
      if (u.createdAt < since.gte && !(await this.db.notice.count({ where: { userId: u.id, kind: 'week', createdAt: since } }))
        && (await this.db.post.count({ where: { authorId: u.id, removed: null, createdAt: since } })
          + await this.db.comment.count({ where: { authorId: u.id, deleted: false, createdAt: since } })))
        await this.db.notice.create({ data: { userId: u.id, kind: 'week', actor: u.username } });
    }
    const items = await this.db.notice.findMany({ where: { userId: u.id }, orderBy: { createdAt: 'desc' }, take: 50 });
    // Opening the inbox reads everything in it.
    await this.db.user.update({ where: { id: u.id }, data: { noticesSeenAt: new Date() } });
    return { muted: u.muted, keywords: u.keywords, quietFrom: u.quietFrom, quietTo: u.quietTo, items: items.map((n) => ({ kind: n.kind, actor: n.actor, postId: n.postId })) };
  }

  @Post('keywords')
  async keywords(@Req() r: any, @Body() b: any) {
    const list = words(b.keywords);
    if (list.length > 20) throw new BadRequestException('At most 20 keywords');
    await this.db.user.update({ where: { id: r.userId }, data: { keywords: list } });
    return { keywords: list };
  }

  @Post('quiet-hours')
  async quiet(@Req() r: any, @Body() b: any) {
    const ok = (n: unknown) => typeof n === 'number' && Number.isInteger(n) && n >= 0 && n < 1440;
    const off = b.from == null && b.to == null;
    if (!off && !(ok(b.from) && ok(b.to) && b.from !== b.to)) throw new BadRequestException('Bad hours');
    await this.db.user.update({ where: { id: r.userId }, data: { quietFrom: off ? null : b.from, quietTo: off ? null : b.to } });
    return { ok: true };
  }

  @Post('muted')
  async mute(@Req() r: any, @Body() b: any) {
    if (!Array.isArray(b.muted) || !b.muted.every((k: unknown) => k === 'reply' || k === 'award' || k === 'mention' || k === 'follow' || k === 'keyword' || k === 'mod' || k === 'gift' || k === 'post' || k === 'week' || k === 'invite' || k === 'convinced' || k === 'outcome')) throw new BadRequestException();
    await this.db.user.update({ where: { id: r.userId }, data: { muted: [...new Set<string>(b.muted)] } });
    return { ok: true };
  }
}
