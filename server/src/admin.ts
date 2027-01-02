import { BadRequestException, Body, CanActivate, Controller, ExecutionContext, Get, Injectable, NotFoundException, Post, Query, Req, Param, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import * as argon2 from 'argon2';
import { randomBytes } from 'crypto';
import { Auth, Db, str } from './core';
import { imageName } from './media';

/** What each staff role may open. Owners also manage roles. */
export const ROLES: Record<string, string[]> = {
  owner: ['me', 'stats', 'reports', 'resolve', 'users', 'suspend', 'role', 'ponds', 'pond', 'complaints', 'ads', 'contests', 'errors', 'log'],
  admin: ['me', 'stats', 'reports', 'resolve', 'users', 'suspend', 'ponds', 'pond', 'complaints', 'ads', 'contests', 'errors', 'log'],
  moderator: ['me', 'stats', 'reports', 'resolve', 'users', 'suspend', 'ponds', 'complaints'],
  support: ['me', 'stats', 'users', 'complaints'],
};

const owners = () => (process.env.ADMIN_IDS ?? '').split(',').filter(Boolean);
/** ADMIN_IDS are always owners; everyone else gets the role stored on the account. */
const roleOf = async (db: Db, id: string) =>
  owners().includes(id) ? 'owner' : (await db.user.findUnique({ where: { id }, select: { role: true } }))?.role ?? '';

@Injectable()
export class Admin implements CanActivate {
  constructor(private db: Db) {}
  async canActivate(ctx: ExecutionContext) {
    const req = ctx.switchToHttp().getRequest();
    req.role = await roleOf(this.db, req.userId);
    const area = String(req.path).split('/')[2] ?? '';
    return ROLES[req.role]?.includes(area.toLowerCase()) ?? false;
  }
}

/** Creates the first owner from ADMIN_EMAIL and ADMIN_PASSWORD. An existing account is promoted only if that password is its own. */
export async function seedOwner(db: Db) {
  const email = process.env.ADMIN_EMAIL?.toLowerCase(), password = process.env.ADMIN_PASSWORD;
  if (!email || !password) return;
  if (password.length < 12) return console.error('ADMIN_PASSWORD needs at least 12 characters');
  const u = await db.user.findUnique({ where: { email } });
  if (!u) {
    await db.user.create({ data: { email, username: 'gp_' + randomBytes(4).toString('hex'), password: await argon2.hash(password), birthDate: new Date('1990-01-01'), verified: true, role: 'owner' } });
  } else if (await argon2.verify(u.password, password)) {
    await db.user.update({ where: { id: u.id }, data: { role: 'owner' } });
  } else console.error('ADMIN_EMAIL belongs to an account with another password');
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

  @Get('me')
  me(@Req() r: any) {
    return { role: r.role, can: ROLES[r.role] };
  }

  @Post('role')
  async role(@Req() r: any, @Body() b: any) {
    const id = str(b.id, 50), role = str(b.role, 20, 0);
    if (role && !Object.prototype.hasOwnProperty.call(ROLES, role)) throw new BadRequestException('Unknown role');
    if (id === r.userId || owners().includes(id)) throw new BadRequestException('This role cannot be changed here');
    await this.db.user.update({ where: { id }, data: { role } });
    await this.log(r.userId, `role.${role || 'none'}`, id);
    return { ok: true };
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
    const rows = await this.db.user.findMany({ where: { username: { contains: String(q ?? '').toLowerCase() } }, orderBy: { createdAt: 'desc' }, take: 50, select: { id: true, username: true, suspendedAt: true, role: true, createdAt: true } });
    return rows.map((u) => ({ id: u.id, username: u.username, suspended: u.suspendedAt !== null, role: owners().includes(u.id) ? 'owner' : u.role, joined: u.createdAt }));
  }

  @Post('suspend')
  async suspend(@Req() r: any, @Body() b: any) {
    const id = str(b.id, 50);
    if (await roleOf(this.db, id)) throw new BadRequestException('Staff cannot be suspended; remove the role first');
    const done = await this.db.user.updateMany({ where: { id }, data: { suspendedAt: b.suspended === true ? new Date() : null } });
    if (!done.count) throw new NotFoundException('No such user');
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
    const done = await this.db.pond.updateMany({ where: { name: str(b.name, 50) }, data: { closed: b.closed === true } });
    if (!done.count) throw new NotFoundException('No such pond');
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
    // One card per item, most reported first.
    const items = new Map<string, { type: string; id: string; text: string; reason: string; count: number }>();
    const add = (type: string, id: string, text: string, reason: string) => {
      const x = items.get(type + id);
      if (!x) return items.set(type + id, { type, id, text, reason, count: 1 });
      x.count++;
      if (!x.reason.split(' | ').includes(reason)) x.reason += ' | ' + reason;
    };
    const people = await this.db.userReport.findMany({ include: { user: { select: { username: true } } } });
    for (const r of people) add('user', r.userId, '@' + r.user.username, r.reason);
    const capsules = await this.db.capsuleReport.findMany({ include: { capsule: true } });
    for (const r of capsules) add('capsule', r.capsuleId, r.capsule.text, r.reason);
    for (const r of comments) add('comment', r.commentId, r.comment.text, r.reason);
    for (const r of posts) add('post', r.postId, r.post.text, r.reason);
    for (const f of flagged) {
      const m = messages.find((x) => x.id === f.messageId);
      if (m) add('message', m.id, m.text, f.reason);
    }
    return [...items.values()].sort((a, b) => b.count - a.count);
  }

  @Post('resolve')
  async resolve(@Req() r: any, @Body() b: any) {
    const id = str(b.id, 50);
    const remove = b.remove === true;
    await this.log(r.userId, `report.${remove ? 'remove' : 'dismiss'}`, id);
    if (b.type === 'post') {
      if (remove) await this.db.post.updateMany({ where: { id }, data: { removed: 'Removed by admin' } });
      await this.db.report.deleteMany({ where: { postId: id } });
    } else if (b.type === 'user') {
      // Suspension has its own button and rules; this only closes the reports.
      await this.db.userReport.deleteMany({ where: { userId: id } });
    } else if (b.type === 'capsule') {
      if (remove) await this.db.capsule.deleteMany({ where: { id } });
      await this.db.capsuleReport.deleteMany({ where: { capsuleId: id } });
    } else if (b.type === 'comment') {
      if (remove) await this.db.comment.updateMany({ where: { id }, data: { deleted: true, text: '', effects: [], sticker: null, image: null, video: null } });
      await this.db.post.updateMany({ where: { bestCommentId: id }, data: { bestCommentId: null } });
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
