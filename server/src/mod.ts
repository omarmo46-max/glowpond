import { BadRequestException, Body, ConflictException, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, str, words, announce, PENDING } from './core';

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

  /** Posts waiting for a moderator, oldest first. */
  @Get('ponds/:pond/pending')
  async pending(@Req() r: any, @Param('pond') name: string) {
    await this.staff(r.userId, name);
    const pond = await this.db.pond.findUniqueOrThrow({ where: { name } });
    const rows = await this.db.post.findMany({ where: { pondId: name, removed: PENDING }, orderBy: { createdAt: 'asc' }, take: 50, include: { author: { select: { username: true } } } });
    const sources = await this.db.post.findMany({ where: { id: { in: rows.flatMap((p) => p.repostOf ? [p.repostOf] : []) }, removed: null }, select: { id: true, text: true } });
    return { approval: pond.approval, posts: rows.map((p) => ({ id: p.id, author: p.author.username, text: p.text, link: p.link, poll: p.poll,
      images: [...(p.image ? [p.image] : []), ...p.images, ...p.pollImages.filter(Boolean)], video: !!p.video,
      shared: sources.find((s) => s.id === p.repostOf)?.text ?? null })) };
  }

  @Post('ponds/:pond/approval')
  async approval(@Req() r: any, @Param('pond') name: string, @Body() b: any) {
    await this.staff(r.userId, name);
    await this.db.pond.update({ where: { name }, data: { approval: b.on === true } });
    return { ok: true };
  }

  @Post('posts/:id/decide')
  async decide(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const p = await this.db.post.findUnique({ where: { id } });
    if (!p || p.removed !== PENDING) throw new NotFoundException('Already decided');
    await this.staff(r.userId, p.pondId);
    if (typeof b.approve !== 'boolean') throw new BadRequestException();
    const reason = b.approve ? 'Post approved' : str(b.reason, 200);
    if (reason === PENDING) throw new BadRequestException('Bad reason');
    // A scheduled post keeps its time; others appear now.
    const edited = p.editedAt != null && p.createdAt <= new Date(); // an old post back from review keeps its place
    const createdAt = edited || p.createdAt > new Date() ? p.createdAt : new Date();
    // Only the first of two moderators deciding at once wins.
    const done = await this.db.post.updateMany({ where: { id, removed: PENDING }, data: b.approve ? { removed: null, createdAt, announceLater: createdAt > new Date() } : { removed: reason } });
    if (!done.count) throw new NotFoundException('Already decided');
    await this.db.modAction.create({ data: { modId: r.userId, postId: id, reason } });
    if (b.approve && !edited && createdAt <= new Date()) await announce(this.db, p);
    return { ok: true };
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
    return posts.map((p) => ({ id: p.id, pond: p.pondId, text: p.text, reason: p.removed === PENDING ? 'Waiting for approval' : p.removed, status: p.appeal?.status ?? null, canAppeal: !p.appeal && p.removed !== ADMIN_REASON && p.removed !== PENDING }));
  }

  @Post('posts/:id/appeal')
  async appeal(@Req() r: any, @Param('id') postId: string, @Body() b: any) {
    const p = await this.db.post.findUnique({ where: { id: postId }, include: { appeal: true } });
    if (!p || p.authorId !== r.userId || !p.removed) throw new NotFoundException();
    if (p.removed === PENDING) throw new ForbiddenException('This post is still waiting for approval');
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
