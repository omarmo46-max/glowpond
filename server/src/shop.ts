import { BadRequestException, Body, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Query, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, glowOf } from './core';

/** level: Glow needed (never spent). cost: points one unlock takes. uses: how many sends it gives. */
type Price = { level: number; cost: number; uses: number };
const p = (level: number, cost: number, uses: number): Price => ({ level, cost, uses });
const PRICES: Record<string, Price> = {};
const add = (kind: string, names: string, price: Price) => names.split(' ').forEach((n) => (PRICES[`${kind}:${n}`] = price));

// Stickers shipped in the app and the three streak rewards are not listed, so they stay free.
add('sticker', 'bloop_typing bloop_tea bloop_facepalm bloop_cry bloop_hype bloop_shock bloop_sleepy bloop_frozen bloop_lost bloop_pipe frog_blink frog_tea frog_cool frog_dance frog_facepalm frog_sleep', p(24, 30, 30));
add('sticker', 'cat_happy cat_love cat_sleep cat_cry cat_cool cat_shock food_pizza food_taco food_donut', p(120, 60, 25));
add('sticker', 'ghost_joy ghost_wow ghost_sleep game_pad game_wow game_dice beach boxer chef flex king nope party rage run', p(360, 100, 25));
add('gift', 'sunflower blossom bear_brown giftbox', p(10, 20, 8));
add('gift', 'hibiscus bouquet bear_pink chocolate balloon perfume star', p(50, 40, 6));
add('gift', 'lotus bear_blue bear_violet cake ring necklace', p(200, 80, 4));
add('gift', 'bear_gold crown diamond swan', p(1000, 200, 3));

const WELCOME = 60, DAILY = 5, POINTS = 10, XP = 6;
/** Daily tasks, checked from what was really written. Replies to yourself and repeats on one post do not count. */
const QUESTS = { post: 1, comment: 3 } as const;

async function progress(db: Db, userId: string) {
  const since = new Date(today() + 'T00:00:00Z'), now = new Date();
  const [post, comments] = await Promise.all([
    db.post.count({ where: { authorId: userId, createdAt: { gte: since, lte: now } } }),
    db.comment.findMany({ where: { authorId: userId, createdAt: { gte: since }, post: { authorId: { not: userId } } }, distinct: ['postId'], select: { postId: true }, take: 3 }),
  ]);
  return { post: Math.min(post, 1), comment: comments.length };
}
const today = () => new Date().toISOString().slice(0, 10);

/** [score needed, Glow needed]. High ranks cannot be reached alone: other people have to value what you share. */
const RANKS = [[0, 0], [40, 0], [150, 0], [400, 30], [1000, 150], [2500, 500]];
/** Two quiet weeks lower the shown rank by one, four by two at most. Being active restores it; nothing bought is lost. */
export function rankOf(glow: number, xp: number, activeDay: string, now = Date.now()) {
  const score = Math.max(0, glow) + xp;
  const earned = RANKS.filter(([s, g]) => score >= s && glow >= g).length - 1;
  const idle = activeDay ? Math.floor((now - Date.parse(activeDay)) / 864e5) : 0;
  const rank = Math.max(0, earned - Math.min(2, Math.floor(idle / 14)));
  return { score, rank, resting: rank < earned, next: RANKS[earned + 1]?.[0] ?? null, nextGlow: RANKS[earned + 1]?.[1] ?? 0 };
}

/** The latest day the person claimed, posted or commented. */
async function lastActive(db: Db, authorId: string, claimedDay: string) {
  const newest = { where: { authorId, createdAt: { lte: new Date() } }, orderBy: { createdAt: 'desc' as const }, select: { createdAt: true } };
  const [post, comment] = await Promise.all([db.post.findFirst(newest), db.comment.findFirst(newest)]);
  return [claimedDay, post?.createdAt.toISOString().slice(0, 10) ?? '', comment?.createdAt.toISOString().slice(0, 10) ?? ''].sort()[2];
}

async function status(db: Db, userId: string) {
  const [w, glow, owned] = await Promise.all([
    db.wallet.upsert({ where: { userId }, create: { userId }, update: {} }),
    glowOf(db, userId),
    db.unlock.findMany({ where: { userId } }),
  ]);
  const done = await progress(db, userId);
  const claimed = w.quests.startsWith(today()) ? w.quests : '';
  const quests = (Object.keys(QUESTS) as (keyof typeof QUESTS)[]).map((id) => ({ id, done: done[id], goal: QUESTS[id], claimed: claimed.includes(id), points: POINTS, xp: XP }));
  return { quests, ...rankOf(glow, w.xp, await lastActive(db, userId, w.claimedDay)), glow, points: Math.max(0, WELCOME + Math.max(0, glow) + w.bonus - w.spent), canClaim: w.claimedDay !== today(), daily: DAILY,
    items: Object.entries(PRICES).map(([item, price]) => ({ item, ...price, left: owned.find((o) => o.item === item)?.uses ?? 0 })) };
}

/** Gives the use back when what it paid for was not created. */
export async function refundUse(db: Db, userId: string, item: string) {
  if (PRICES[item]) await db.unlock.updateMany({ where: { userId, item }, data: { uses: { increment: 1 } } });
}

/** Takes one use of a priced item. The condition and the decrement are one statement, so two sends cannot share a use. */
export async function spendUse(db: Db, userId: string, item: string) {
  if (!PRICES[item]) return;
  const done = await db.unlock.updateMany({ where: { userId, item, uses: { gt: 0 } }, data: { uses: { decrement: 1 } } });
  if (!done.count) throw new ForbiddenException('Locked: unlock it again in the sticker or gift shop');
}

/** Stickers written as :name: inside a chat message. */
export async function spendInText(db: Db, userId: string, text: string, before = '') {
  for (const name of new Set([...text.matchAll(/:([a-z_]+):/g)].map((m) => m[1])))
    if (!before.includes(`:${name}:`)) await spendUse(db, userId, `sticker:${name}`);
}

@Controller('shop')
@UseGuards(Auth)
export class ShopApi {
  constructor(private db: Db) {}

  @Get()
  get(@Req() r: any) {
    return status(this.db, r.userId);
  }

  private seen = new Map<string, { at: number; rank: number }>();

  /** Ranks of up to 40 people at once, remembered for ten minutes. */
  @Get('ranks')
  async ranks(@Query('names') names?: string) {
    const out: Record<string, number> = {};
    for (const name of String(names ?? '').split(',').filter(Boolean).slice(0, 40)) {
      let hit = this.seen.get(name);
      if (!hit || Date.now() - hit.at > 600000) {
        const u = await this.db.user.findUnique({ where: { username: name }, include: { wallet: true } });
        if (!u || u.deleteAt || u.pausedAt) continue;
        const rank = rankOf(await glowOf(this.db, u.id), u.wallet?.xp ?? 0, await lastActive(this.db, u.id, u.wallet?.claimedDay ?? '')).rank;
        if (this.seen.size > 5000) this.seen.clear();
        this.seen.set(name, (hit = { at: Date.now(), rank }));
      }
      out[name] = hit.rank;
    }
    return out;
  }

  @Post('daily')
  async daily(@Req() r: any) {
    await status(this.db, r.userId);
    await this.db.wallet.updateMany({ where: { userId: r.userId, claimedDay: { not: today() } }, data: { claimedDay: today(), bonus: { increment: DAILY } } });
    return status(this.db, r.userId);
  }

  @Post('quest')
  async quest(@Req() r: any, @Body() b: any) {
    const s = await status(this.db, r.userId);
    const q = s.quests.find((x) => x.id === b.id);
    if (!q || q.claimed || q.done < q.goal) throw new BadRequestException('Task not finished or already claimed');
    const w = await this.db.wallet.findUniqueOrThrow({ where: { userId: r.userId } });
    const kept = w.quests.startsWith(today()) ? w.quests : today();
    // Written only if nothing changed meanwhile, so a double tap pays once.
    await this.db.wallet.updateMany({ where: { userId: r.userId, quests: w.quests }, data: { quests: `${kept},${q.id}`, bonus: { increment: q.points }, xp: { increment: q.xp } } });
    return status(this.db, r.userId);
  }

  @Post('buy')
  async buy(@Req() r: any, @Body() b: any) {
    const item = String(b.item), price = Object.prototype.hasOwnProperty.call(PRICES, item) ? PRICES[item] : null;
    if (!price) throw new BadRequestException('Unknown item');
    const s = await status(this.db, r.userId);
    // Stickers open with activity as well as Glow, so a quiet member still moves forward. Gifts stay Glow-only.
    const have = item.startsWith('sticker:') ? s.score : s.glow;
    if (have < price.level) throw new ForbiddenException(`You need level ${price.level} first`);
    if (s.items.find((i) => i.item === item)!.left > 0) throw new BadRequestException('Still unlocked');
    await this.db.$transaction(async (tx) => {
      const paid = await tx.wallet.updateMany({ where: { userId: r.userId, spent: { lte: WELCOME + Math.max(0, s.glow) - price.cost + (await tx.wallet.findUniqueOrThrow({ where: { userId: r.userId } })).bonus } }, data: { spent: { increment: price.cost } } });
      if (!paid.count) throw new ForbiddenException('Not enough points');
      // Two taps at once: only one fills the empty unlock, and the other payment is rolled back.
      await tx.unlock.createMany({ data: [{ userId: r.userId, item, uses: 0 }], skipDuplicates: true });
      const filled = await tx.unlock.updateMany({ where: { userId: r.userId, item, uses: 0 }, data: { uses: price.uses } });
      if (!filled.count) throw new BadRequestException('Still unlocked');
    });
    return status(this.db, r.userId);
  }
}
