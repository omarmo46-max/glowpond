import { Controller, Get, Query } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Db, dateRange, str } from './core';

/** Public search. Postgres is enough at this size; Meilisearch can replace it behind the same route. */
@Controller('search')
@Throttle({ default: { limit: 30, ttl: 60000 } })
export class SearchApi {
  constructor(private db: Db) {}

  @Get()
  async search(@Query('q') q?: string, @Query('pond') pond?: string, @Query('from') from?: string, @Query('to') to?: string) {
    // Escape LIKE wildcards so they match as plain characters.
    const term = str(q, 50, 2).trim().replace(/[\\%_]/g, '\\$&');
    const has = { contains: term, mode: 'insensitive' as const };
    const [posts, ponds, users] = await Promise.all([
      this.db.post.findMany({
        where: { removed: null, archivedAt: null, createdAt: dateRange(from, to), text: has, pondId: pond ? String(pond) : undefined, author: { deleteAt: null, pausedAt: null } },
        orderBy: { createdAt: 'desc' }, take: 25, select: { id: true, pondId: true, text: true, author: { select: { username: true } } },
      }),
      this.db.pond.findMany({ where: { name: has }, take: 10, select: { name: true } }),
      this.db.user.findMany({ where: { username: has, deleteAt: null, pausedAt: null }, take: 10, select: { username: true } }),
    ]);
    return { posts: posts.map((p) => ({ id: p.id, pond: p.pondId, text: p.text, author: p.author.username })),
      ponds: ponds.map((p) => p.name), users: users.map((u) => u.username) };
  }
}
