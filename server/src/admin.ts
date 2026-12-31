import { BadRequestException, Body, CanActivate, Controller, ExecutionContext, Get, Injectable, Post, Query, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Auth, Db, str } from './core';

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
    return { users, newUsers, activeUsers: active.length, posts, comments, ponds };
  }

  @Get('users')
  async users(@Query('q') q?: string) {
    const rows = await this.db.user.findMany({ where: { username: { contains: String(q ?? '').toLowerCase() } }, orderBy: { createdAt: 'desc' }, take: 50, select: { id: true, username: true, suspendedAt: true } });
    return rows.map((u) => ({ id: u.id, username: u.username, suspended: u.suspendedAt !== null }));
  }

  @Post('suspend')
  async suspend(@Body() b: any) {
    const id = str(b.id, 50);
    if ((process.env.ADMIN_IDS ?? '').split(',').includes(id)) throw new BadRequestException('Admins cannot be suspended');
    await this.db.user.update({ where: { id }, data: { suspendedAt: b.suspended === true ? new Date() : null } });
    return { ok: true };
  }

  @Get('ponds')
  async ponds() {
    const rows = await this.db.pond.findMany({ take: 200, include: { _count: { select: { members: true } } } });
    return rows.map((p) => ({ name: p.name, closed: p.closed, members: p._count.members }));
  }

  @Post('pond')
  async pond(@Body() b: any) {
    await this.db.pond.update({ where: { name: str(b.name, 50) }, data: { closed: b.closed === true } });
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
  async resolve(@Body() b: any) {
    const id = str(b.id, 50);
    const remove = b.remove === true;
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
