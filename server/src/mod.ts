import { BadRequestException, Body, ConflictException, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, str, words } from './core';

const ADMIN_REASON = 'Removed by admin';

@Controller()
@UseGuards(Auth)
export class ModApi {
  constructor(private db: Db) {}

  private async staff(userId: string, pondId: string) {
    const m = await this.db.membership.findUnique({ where: { userId_pondId: { userId, pondId } } });
    if (!m || m.banned || m.role === 'MEMBER') throw new ForbiddenException('Moderators only');
  }

  /** AutoMod list, open appeals and the latest actions of a pond. */
  @Get('ponds/:pond/mod')
  async overview(@Req() r: any, @Param('pond') name: string) {
    await this.staff(r.userId, name);
    const pond = await this.db.pond.findUniqueOrThrow({ where: { name } });
    const appeals = await this.db.appeal.findMany({ where: { status: 'open', post: { pondId: name } }, include: { post: true } });
    const posts = await this.db.post.findMany({ where: { pondId: name }, select: { id: true } });
    const log = await this.db.modAction.findMany({ where: { postId: { in: posts.map((p) => p.id) } }, orderBy: { createdAt: 'desc' }, take: 50 });
    const mods = await this.db.user.findMany({ where: { id: { in: log.map((a) => a.modId) } }, select: { id: true, username: true } });
    return {
      words: pond.blockedWords,
      appeals: appeals.map((a) => ({ id: a.id, text: a.text, post: a.post.text, reason: a.post.removed })),
      log: log.map((a) => ({ mod: mods.find((m) => m.id === a.modId)?.username ?? '?', reason: a.reason, at: a.createdAt })),
    };
  }

  @Post('ponds/:pond/automod')
  async automod(@Req() r: any, @Param('pond') name: string, @Body() b: any) {
    await this.staff(r.userId, name);
    await this.db.pond.update({ where: { name }, data: { blockedWords: words(b.words) } });
    return { ok: true };
  }

  /** The author's removed posts, with the reason and any appeal. */
  @Get('me/removed')
  async removed(@Req() r: any) {
    const posts = await this.db.post.findMany({ where: { authorId: r.userId, removed: { not: null } }, include: { appeal: true }, orderBy: { createdAt: 'desc' } });
    return posts.map((p) => ({ id: p.id, pond: p.pondId, text: p.text, reason: p.removed, status: p.appeal?.status ?? null, canAppeal: !p.appeal && p.removed !== ADMIN_REASON }));
  }

  @Post('posts/:id/appeal')
  async appeal(@Req() r: any, @Param('id') postId: string, @Body() b: any) {
    const p = await this.db.post.findUnique({ where: { id: postId }, include: { appeal: true } });
    if (!p || p.authorId !== r.userId || !p.removed) throw new NotFoundException();
    if (p.removed === ADMIN_REASON) throw new ForbiddenException('Admin removals cannot be appealed here');
    if (p.appeal) throw new ConflictException('Already appealed');
    await this.db.appeal.create({ data: { postId, text: str(b.text, 500, 3) } });
    return { ok: true };
  }

  @Post('appeals/:id')
  async answer(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const a = await this.db.appeal.findUnique({ where: { id }, include: { post: true } });
    if (!a || a.status !== 'open') throw new NotFoundException();
    await this.staff(r.userId, a.post.pondId);
    if (typeof b.accept !== 'boolean') throw new BadRequestException();
    const restore = b.accept && a.post.removed !== ADMIN_REASON;
    await this.db.$transaction([
      this.db.appeal.update({ where: { id }, data: { status: restore ? 'accepted' : 'rejected' } }),
      ...(restore ? [this.db.post.update({ where: { id: a.postId }, data: { removed: null } })] : []),
      this.db.modAction.create({ data: { modId: r.userId, postId: a.postId, reason: restore ? 'Appeal accepted' : 'Appeal rejected' } }),
    ]);
    return { ok: true };
  }
}
