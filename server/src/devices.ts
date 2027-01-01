import { BadRequestException, Controller, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import * as jwt from 'jsonwebtoken';
import { Auth, Db, session } from './core';

const sidOf = (r: any) => (jwt.decode(String(r.headers.authorization).replace('Bearer ', '')) as jwt.JwtPayload | null)?.sid ?? '';

@Controller('me')
@UseGuards(Auth)
export class DevicesApi {
  constructor(private db: Db) {}

  /** Sessions that can still be used: same token version, used in the last 7 days. */
  @Get('sessions')
  async list(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    const rows = await this.db.session.findMany({
      where: { userId: u.id, version: u.tokenVersion, revoked: false, lastAt: { gt: new Date(Date.now() - 7 * 864e5) } },
      orderBy: { lastAt: 'desc' }, take: 50,
    });
    const mine = sidOf(r);
    return rows.map((s) => ({ id: s.id, device: s.device, createdAt: s.createdAt, lastAt: s.lastAt, current: s.id === mine }));
  }

  @Post('sessions/:id/end')
  async end(@Req() r: any, @Param('id') id: string) {
    if (id === sidOf(r)) throw new BadRequestException('Use log out for this device');
    const done = await this.db.session.updateMany({ where: { id, userId: r.userId }, data: { revoked: true } });
    if (!done.count) throw new NotFoundException();
    return { ok: true };
  }

  /** A fresh week for someone who is still using the app; same session, so ending it still works. */
  @Post('refresh')
  async refresh(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    return session(u.id, u.tokenVersion, sidOf(r) || undefined);
  }

  /** Numbers about your own posts only. */
  @Get('creator')
  async creator(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    const mine = { authorId: u.id, removed: null, createdAt: { lte: new Date() } };
    const [posts, comments, awards, saves, followers, votes, top] = await Promise.all([
      this.db.post.count({ where: mine }),
      this.db.comment.count({ where: { deleted: false, authorId: { not: u.id }, post: mine } }),
      this.db.award.count({ where: { post: mine } }),
      this.db.save.count({ where: { userId: { not: u.id }, post: mine } }),
      this.db.follow.count({ where: { followed: u.username } }),
      this.db.vote.aggregate({ _sum: { value: true }, where: { post: mine } }),
      this.db.post.findMany({ where: mine, orderBy: { votes: { _count: 'desc' } }, take: 5,
        select: { id: true, text: true, pondId: true, _count: { select: { votes: true, comments: true } } } }),
    ]);
    return { posts, comments, awards, saves, followers, glow: votes._sum.value ?? 0,
      top: top.map((p) => ({ text: p.text.slice(0, 120), pond: p.pondId, votes: p._count.votes, comments: p._count.comments })) };
  }
}
