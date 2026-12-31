import { BadRequestException, Body, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, notify, str } from './core';

@Controller()
@UseGuards(Auth)
export class CoauthorApi {
  constructor(private db: Db) {}

  /** True if either person blocked the other. */
  private async blocked(a: string, b: string) {
    const [x, y] = await Promise.all([a, b].map((id) => this.db.user.findUniqueOrThrow({ where: { id } })));
    return !!(await this.db.block.count({ where: { OR: [{ blockerId: a, blocked: y.username }, { blockerId: b, blocked: x.username }] } }));
  }

  /** The author invites one co-author; an empty name removes the invite and the co-author. */
  @Post('posts/:id/coauthor')
  async invite(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const p = await this.db.post.findUnique({ where: { id } });
    if (!p || p.authorId !== r.userId || p.removed || p.repostOf) throw new NotFoundException();
    const name = str(b.username ?? '', 20, 0).trim().toLowerCase();
    if (!name) {
      await this.db.post.update({ where: { id }, data: { inviteId: null, coauthorId: null } });
      return { ok: true };
    }
    const u = await this.db.user.findUnique({ where: { username: name } });
    if (!u || u.deleteAt || u.pausedAt) throw new NotFoundException('No such user');
    if (u.id === r.userId) throw new BadRequestException('You already wrote it');
    if (await this.blocked(r.userId, u.id)) throw new ForbiddenException('You cannot invite this person');
    const m = await this.db.membership.findUnique({ where: { userId_pondId: { userId: u.id, pondId: p.pondId } } });
    if (m?.banned) throw new ForbiddenException('They are banned from this pond');
    if (!m && (await this.db.pond.findUnique({ where: { name: p.pondId } }))?.private) throw new ForbiddenException('Only members of this private pond can co-author');
    await this.db.post.update({ where: { id }, data: { inviteId: u.id, coauthorId: null } });
    await notify(this.db, u.id, r.userId, 'mention');
    return { ok: true };
  }

  @Get('me/coauthor-invites')
  async invites(@Req() r: any) {
    const rows = await this.db.post.findMany({
      where: { inviteId: r.userId, removed: null, archivedAt: null, author: { deleteAt: null, pausedAt: null } },
      orderBy: { createdAt: 'desc' }, take: 50, include: { author: { select: { username: true } } },
    });
    return rows.map((p) => ({ id: p.id, pond: p.pondId, author: p.author.username, text: p.text.slice(0, 200) }));
  }

  @Post('posts/:id/coauthor/answer')
  async answer(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const p = await this.db.post.findUnique({ where: { id } });
    if (!p || p.inviteId !== r.userId || p.removed) throw new NotFoundException('No such invite');
    const accept = b.accept === true;
    if (accept && (await this.blocked(p.authorId, r.userId))) throw new ForbiddenException();
    await this.db.post.update({ where: { id }, data: { inviteId: null, coauthorId: accept ? r.userId : null } });
    return { ok: true };
  }
}
