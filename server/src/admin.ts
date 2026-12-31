import { BadRequestException, Body, CanActivate, Controller, ExecutionContext, Get, Injectable, Post, Query, Req, Param, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Auth, Db, str } from './core';
import { imageName } from './media';

/** Platform admins are listed by user id, never by a claimable name. */
@Injectable()
export class Admin implements CanActivate {
  canActivate(ctx: ExecutionContext) {
    const ids = (process.env.ADMIN_IDS ?? '').split(',').filter(Boolean);
    return ids.includes(ctx.switchToHttp().getRequest().userId);
  }
}

@Controller('admin')
@UseGuards(Auth, Admin)
export class AdminApi {
  constructor(private db: Db) {}

  /** Every change an admin makes is written down. */
  private log(adminId: string, action: string, target: string) {
    return this.db.adminLog.create({ data: { adminId, action, target } });
  }

  /** Of the people who joined in a past week, the share seen again in the last 7 days. */
  private async retention(daysAgo: number) {
    const day = 86400000, now = Date.now();
    const joined = await this.db.user.findMany({ where: { createdAt: { gte: new Date(now - (daysAgo + 7) * day), lt: new Date(now - daysAgo * day) } }, select: { id: true } });
    if (!joined.length) return 0;
    const back = await this.db.session.findMany({ where: { userId: { in: joined.map((u) => u.id) }, lastAt: { gte: new Date(now - 7 * day) } }, distinct: ['userId'], select: { userId: true } });
    return Math.round((back.length * 100) / joined.length);
  }

  @Get('ads')
  ads() {
    return this.db.ad.findMany({ orderBy: { createdAt: 'desc' }, take: 50 });
  }

  @Post('ads')
  async addAd(@Req() r: any, @Body() b: any) {
    const url = str(b.url, 500, 10);
    if (!/^https:\/\/[^\s]+$/.test(url)) throw new BadRequestException('An https link is needed');
    if (!Number.isInteger(b.days) || b.days < 1 || b.days > 365 || !Number.isInteger(b.perRun) || b.perRun < 1 || b.perRun > 20) throw new BadRequestException('Bad limits');
    if (b.placement !== 'feed' && b.placement !== 'post') throw new BadRequestException('Bad placement');
    const ad = await this.db.ad.create({ data: { text: str(b.text, 200), url, image: imageName(b.image), placement: b.placement, perRun: b.perRun, expiresAt: new Date(Date.now() + b.days * 86400000) } });
    await this.log(r.userId, 'ad.create', ad.id);
    return { ok: true };
  }

  @Post('ads/:id/delete')
  async deleteAd(@Req() r: any, @Param('id') id: string) {
    await this.db.ad.deleteMany({ where: { id } });
    await this.log(r.userId, 'ad.delete', id);
    return { ok: true };
  }

  @Get('complaints')
  async complaints() {
    const rows = await this.db.complaint.findMany({ where: { done: false }, orderBy: { createdAt: 'asc' }, take: 50, include: { user: { select: { username: true } } } });
    return rows.map((c) => ({ id: c.id, text: c.text, username: c.user.username, createdAt: c.createdAt }));
  }

  @Post('complaints/:id/done')
  async done(@Req() r: any, @Param('id') id: string) {
    await this.db.complaint.updateMany({ where: { id }, data: { done: true } });
    await this.log(r.userId, 'complaint.done', id);
    return { ok: true };
  }

  @Get('log')
  async history() {
    const rows = await this.db.adminLog.findMany({ orderBy: { createdAt: 'desc' }, take: 100 });
    const admins = await this.db.user.findMany({ where: { id: { in: rows.map((x) => x.adminId) } }, select: { id: true, username: true } });
    return rows.map((x) => ({ ...x, admin: admins.find((a) => a.id === x.adminId)?.username ?? '' }));
  }

  @Get('stats')
  async stats() {
    const week = new Date(Date.now() - 7 * 86400000);
    const [users, newUsers, active, posts, comments, ponds] = await Promise.all([
      this.db.user.count(),
      this.db.user.count({ where: { createdAt: { gte: week } } }),
      this.db.session.findMany({ where: { lastAt: { gte: week } }, distinct: ['userId'], select: { userId: true } }),
      this.db.post.count(),
      this.db.comment.count(),
      this.db.pond.count(),
    ]);
    return { users, newUsers, activeUsers: active.length, posts, comments, ponds, back7: await this.retention(7), back30: await this.retention(30) };
  }

  @Get('users')
  async users(@Query('q') q?: string) {
    const rows = await this.db.user.findMany({ where: { username: { contains: String(q ?? '').toLowerCase() } }, orderBy: { createdAt: 'desc' }, take: 50, select: { id: true, username: true, suspendedAt: true } });
    return rows.map((u) => ({ id: u.id, username: u.username, suspended: u.suspendedAt !== null }));
  }

  @Post('suspend')
  async suspend(@Req() r: any, @Body() b: any) {
    const id = str(b.id, 50);
    if ((process.env.ADMIN_IDS ?? '').split(',').includes(id)) throw new BadRequestException('Admins cannot be suspended');
    await this.db.user.update({ where: { id }, data: { suspendedAt: b.suspended === true ? new Date() : null } });
    await this.log(r.userId, b.suspended === true ? 'user.suspend' : 'user.restore', id);
    return { ok: true };
  }

  @Get('ponds')
  async ponds() {
    const rows = await this.db.pond.findMany({ take: 200, include: { _count: { select: { members: true } } } });
    return rows.map((p) => ({ name: p.name, closed: p.closed, members: p._count.members }));
  }

  @Post('pond')
  async pond(@Req() r: any, @Body() b: any) {
    await this.db.pond.update({ where: { name: str(b.name, 50) }, data: { closed: b.closed === true } });
    await this.log(r.userId, b.closed === true ? 'pond.close' : 'pond.reopen', str(b.name, 50));
    return { ok: true };
  }

  @Get('errors')
  async errors() {
    return this.db.clientError.findMany({ orderBy: { createdAt: 'desc' }, take: 50 });
  }

  @Get('reports')
  async reports() {
    const posts = await this.db.report.findMany({ include: { post: true } });
    const flagged = await this.db.messageReport.findMany();
    const messages = await this.db.message.findMany({ where: { id: { in: flagged.map((f) => f.messageId) } } });
    const comments = await this.db.commentReport.findMany({ include: { comment: true } });
    return [
      ...comments.map((r) => ({ type: 'comment', id: r.commentId, text: r.comment.text, reason: r.reason })),
      ...posts.map((r) => ({ type: 'post', id: r.postId, text: r.post.text, reason: r.reason })),
      ...messages.map((m) => ({ type: 'message', id: m.id, text: m.text, reason: 'abuse' })),
    ];
  }

  @Post('resolve')
  async resolve(@Req() r: any, @Body() b: any) {
    const id = str(b.id, 50);
    const remove = b.remove === true;
    await this.log(r.userId, `report.${remove ? 'remove' : 'dismiss'}`, id);
    if (b.type === 'post') {
      if (remove) await this.db.post.updateMany({ where: { id }, data: { removed: 'Removed by admin' } });
      await this.db.report.deleteMany({ where: { postId: id } });
    } else if (b.type === 'comment') {
      if (remove) await this.db.comment.updateMany({ where: { id }, data: { deleted: true, text: '', effects: [], sticker: null } });
      await this.db.commentReport.deleteMany({ where: { commentId: id } });
    } else {
      if (remove) await this.db.message.deleteMany({ where: { id } });
      await this.db.messageReport.deleteMany({ where: { messageId: id } });
    }
    return { ok: true };
  }
}

/** Crash reports from the app. No account id is stored with them. */
@Controller('errors')
@UseGuards(Auth)
export class ErrorApi {
  constructor(private db: Db) {}

  @Post()
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async add(@Body() b: any) {
    await this.db.clientError.create({ data: { message: str(b.message, 300), stack: str(b.stack, 2000, 0), platform: str(b.platform, 20) } });
    // Old reports are not kept.
    await this.db.clientError.deleteMany({ where: { createdAt: { lt: new Date(Date.now() - 30 * 86400000) } } });
    return { ok: true };
  }
}

/** What signed-in people can reach: running ads, ad clicks, and complaints. */
@Controller()
@UseGuards(Auth)
export class PublicAdminApi {
  constructor(private db: Db) {}

  @Get('ads')
  ads() {
    return this.db.ad.findMany({ where: { expiresAt: { gt: new Date() } }, orderBy: { createdAt: 'desc' }, take: 10, select: { id: true, text: true, url: true, image: true, placement: true, perRun: true } });
  }

  @Post('ads/:id/click')
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  async click(@Param('id') id: string) {
    await this.db.ad.updateMany({ where: { id, expiresAt: { gt: new Date() } }, data: { clicks: { increment: 1 } } });
    return { ok: true };
  }

  @Post('feedback')
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  async feedback(@Req() r: any, @Body() b: any) {
    await this.db.complaint.create({ data: { userId: r.userId, text: str(b.text, 1000, 5) } });
    return { ok: true };
  }
}
