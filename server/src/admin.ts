import { Body, CanActivate, Controller, ExecutionContext, Get, Injectable, Post, UseGuards } from '@nestjs/common';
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
