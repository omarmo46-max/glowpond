import { BadRequestException, Body, Controller, Get, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, avatar, glowOf, style } from './core';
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
        where: { removed: null, archivedAt: null, createdAt: recent, author: { deleteAt: null, pausedAt: null, id: { not: r.userId },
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

  @Get('notices')
  async notices(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    const items = await this.db.notice.findMany({ where: { userId: u.id }, orderBy: { createdAt: 'desc' }, take: 50 });
    return { muted: u.muted, items: items.map((n) => ({ kind: n.kind, actor: n.actor })) };
  }

  @Post('muted')
  async mute(@Req() r: any, @Body() b: any) {
    if (!Array.isArray(b.muted) || !b.muted.every((k: unknown) => k === 'reply' || k === 'award' || k === 'mention' || k === 'follow')) throw new BadRequestException();
    await this.db.user.update({ where: { id: r.userId }, data: { muted: [...new Set<string>(b.muted)] } });
    return { ok: true };
  }
}
