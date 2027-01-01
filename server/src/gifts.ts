import { BadRequestException, Body, Controller, ForbiddenException, Get, HttpException, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { maySee } from './users';
import { Auth, Db, glowOf, notify, str } from './core';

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
    await this.db.gift.create({ data: { fromId: me.id, toId: u.id, gift: gift[0] } });
    await notify(this.db, u.id, me.id, 'gift');
    return { ok: true };
  }
}
