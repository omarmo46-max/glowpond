import { BadRequestException, Body, Controller, ForbiddenException, Get, HttpException, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { maySee } from './users';
import { Auth, Db, glowOf, notify, str, canRead } from './core';
import { refundUse, spendUse } from './shop';

/** System gifts only. id, emoji, Glow needed. Glow is never spent. */
const GIFTS: [string, string, number][] = [
  ['rose', '🌹', 0], ['tulip', '🌷', 0], ['daisy', '🌼', 0],
  ['sunflower', '🌻', 10], ['blossom', '🌸', 10], ['bear_brown', '🧸', 10],
  ['hibiscus', '🌺', 50], ['bouquet', '💐', 50], ['bear_pink', '🧸', 50], ['chocolate', '🍫', 50], ['balloon', '🎈', 50], ['giftbox', '🎁', 10], ['perfume', '🧴', 50], ['star', '⭐', 50],
  ['lotus', '🪷', 200], ['bear_blue', '🧸', 200], ['bear_violet', '🧸', 200], ['cake', '🎂', 200], ['ring', '💍', 200], ['necklace', '📿', 200],
  ['bear_gold', '🧸', 1000], ['crown', '👑', 1000], ['diamond', '💎', 1000], ['swan', '🦢', 1000],
];

@Controller('gifts')
@UseGuards(Auth)
export class GiftApi {
  constructor(private db: Db) {}

  /** Gifts that arrived and were not shown to their receiver yet. */
  @Get('me/new')
  async fresh(@Req() r: any) {
    const rows = await this.db.gift.findMany({
      where: { toId: r.userId, seenAt: null, from: { deleteAt: null, pausedAt: null } },
      orderBy: { createdAt: 'desc' }, take: 6, select: { gift: true, createdAt: true, from: { select: { username: true } } },
    });
    return rows.map((g) => ({ gift: g.gift, from: g.from.username, at: g.createdAt }));
  }

  /** Marks everything up to the newest gift shown, so a later one still plays. */
  @Post('me/seen')
  async seen(@Req() r: any, @Body() b: any) {
    const before = new Date(str(b.before, 40));
    if (isNaN(before.getTime())) throw new BadRequestException('Bad date');
    await this.db.gift.updateMany({ where: { toId: r.userId, seenAt: null, createdAt: { lte: before } }, data: { seenAt: new Date() } });
    return { ok: true };
  }

  /** Gift counts of a post and of its comments, keyed by their ids. */
  @Get('on/post/:id')
  async onPost(@Req() r: any, @Param('id') id: string) {
    if (!(await canRead(this.db, r.userId, id))) throw new NotFoundException('No such post');
    const rows = await this.db.contentGift.findMany({
      where: { OR: [{ postId: id }, { comment: { postId: id, deleted: false } }], from: { deleteAt: null, pausedAt: null } },
      select: { postId: true, commentId: true, gift: true },
    });
    const out: Record<string, Record<string, number>> = {};
    for (const g of rows) {
      const at = (out[(g.commentId ?? g.postId)!] ??= {});
      at[g.gift] = (at[g.gift] ?? 0) + 1;
    }
    return out;
  }

  @Post('on/:kind/:id')
  async give(@Req() r: any, @Param('kind') kind: string, @Param('id') id: string, @Body() b: any) {
    const gift = GIFTS.find((g) => g[0] === str(b.gift, 20));
    if (!gift || (kind !== 'post' && kind !== 'comment')) throw new BadRequestException('No such gift');
    const comment = kind === 'comment' ? await this.db.comment.findUnique({ where: { id } }) : null;
    if (kind === 'comment' && (!comment || comment.deleted)) throw new NotFoundException('No such comment');
    const postId = comment ? comment.postId : id;
    const post = await this.db.post.findUnique({ where: { id: postId } });
    if (!post || post.removed || post.archivedAt || post.createdAt > new Date() || !(await canRead(this.db, r.userId, postId))) throw new NotFoundException('No such post');
    const [me, to] = await Promise.all([
      this.db.user.findUniqueOrThrow({ where: { id: r.userId } }),
      this.db.user.findUniqueOrThrow({ where: { id: (comment ?? post).authorId } }),
    ]);
    if (me.id === to.id) throw new BadRequestException('You cannot gift yourself');
    if (await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: to.username }, { blockerId: to.id, blocked: me.username }] } }))
      throw new ForbiddenException('You cannot send this person a gift');
    if ((await glowOf(this.db, me.id)) < gift[2]) throw new ForbiddenException(`You need ${gift[2]} Glow for this gift`);
    if ((await this.db.contentGift.count({ where: { fromId: me.id, createdAt: { gt: new Date(Date.now() - 864e5) } } })) >= 30)
      throw new HttpException('30 gifts a day is the limit', 429);
    const target = comment ? { commentId: id } : { postId: id };
    if (await this.db.contentGift.findFirst({ where: { fromId: me.id, ...target } })) throw new HttpException('You already gave a gift here', 409);
    await spendUse(this.db, me.id, `gift:${gift[0]}`);
    try {
      await this.db.contentGift.create({ data: { fromId: me.id, gift: gift[0], ...target } });
    } catch (e: any) {
      await refundUse(this.db, me.id, `gift:${gift[0]}`);
      // Two taps at once: the database keeps one.
      if (e.code === 'P2002') throw new HttpException('You already gave a gift here', 409);
      throw e;
    }
    await notify(this.db, to.id, me.id, 'gift', postId);
    return { ok: true };
  }

  @Get(':username')
  async list(@Req() r: any, @Param('username') username: string) {
    const u = await this.db.user.findUnique({ where: { username } });
    if (!u || u.deleteAt || u.pausedAt) throw new NotFoundException('No such user');
    const [glow, got, last] = await Promise.all([
      glowOf(this.db, r.userId),
      this.db.gift.groupBy({ by: ['gift'], where: { toId: u.id }, _count: { _all: true } }),
      this.db.gift.findMany({ where: { toId: u.id, from: { deleteAt: null, pausedAt: null } }, orderBy: { createdAt: 'desc' }, take: 20, select: { gift: true, from: { select: { username: true } } } }),
    ]);
    const open = await maySee(this.db, r.userId, u);
    const count = new Map((open ? got : []).map((g) => [g.gift, g._count._all]));
    return { glow, recent: (u.id === r.userId ? last : []).map((g) => ({ gift: g.gift, from: g.from.username })), gifts: GIFTS.map(([id, emoji, need]) => ({ id, emoji, need, locked: glow < need, received: count.get(id) ?? 0 })) };
  }

  @Post(':username')
  async send(@Req() r: any, @Param('username') username: string, @Body() b: any) {
    const gift = GIFTS.find((g) => g[0] === str(b.gift, 20));
    if (!gift) throw new BadRequestException('No such gift');
    const [me, u] = await Promise.all([
      this.db.user.findUniqueOrThrow({ where: { id: r.userId } }),
      this.db.user.findUnique({ where: { username } }),
    ]);
    if (!u || u.deleteAt || u.pausedAt) throw new NotFoundException('No such user');
    if (u.id === me.id) throw new BadRequestException('You cannot gift yourself');
    if (await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: u.username }, { blockerId: u.id, blocked: me.username }] } }))
      throw new ForbiddenException('You cannot send this person a gift');
    if ((await glowOf(this.db, me.id)) < gift[2]) throw new ForbiddenException(`You need ${gift[2]} Glow for this gift`);
    const today = await this.db.gift.count({ where: { fromId: me.id, createdAt: { gt: new Date(Date.now() - 864e5) } } });
    if (today >= 10) throw new HttpException('10 gifts a day is the limit', 429);
    await spendUse(this.db, me.id, `gift:${gift[0]}`);
    await this.db.gift.create({ data: { fromId: me.id, toId: u.id, gift: gift[0] } });
    await notify(this.db, u.id, me.id, 'gift');
    return { ok: true };
  }
}
