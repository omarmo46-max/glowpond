import { BadRequestException, CanActivate, ExecutionContext, Injectable, UnauthorizedException } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';
import * as jwt from 'jsonwebtoken';
import { randomUUID } from 'crypto';

@Injectable()
export class Db extends PrismaClient {}

export const secret = () => {
  const s = process.env.JWT_SECRET;
  if (!s || s.length < 32) throw new Error('JWT_SECRET must be at least 32 characters');
  return s;
};

/** A token is valid only while its user exists and has not ended their sessions since. */
export async function userOf(db: Db, token: string, device = ''): Promise<string> {
  const p = jwt.verify(token, secret()) as jwt.JwtPayload;
  const u = p.sub ? await db.user.findUnique({ where: { id: p.sub } }) : null;
  if (!u || (p.v ?? 0) !== u.tokenVersion) throw new Error('Session ended');
  if (u.suspendedAt) throw new Error('Account suspended');
  // Tokens made before sessions were listed have no sid and stay valid until they expire.
  if (p.sid) {
    const old = await db.session.findUnique({ where: { id: p.sid } });
    if (old?.revoked) throw new Error('Session ended');
    if (!old) await db.session.createMany({ data: [{ id: p.sid, userId: u.id, version: u.tokenVersion, device: device.slice(0, 40) }], skipDuplicates: true });
    else if (Date.now() - old.lastAt.getTime() > 5 * 60000)
      await db.session.update({ where: { id: p.sid }, data: { lastAt: new Date(), device: device.slice(0, 40) || old.device } });
  }
  return u.id;
}

export const session = (id: string, v = 0, sid: string = randomUUID()) => ({ token: jwt.sign({ sub: id, v, sid }, secret(), { expiresIn: '7d' }) });

@Injectable()
export class Auth implements CanActivate {
  constructor(private db: Db) {}
  async canActivate(ctx: ExecutionContext) {
    const req = ctx.switchToHttp().getRequest();
    try {
      const token = String(req.headers.authorization).replace('Bearer ', '');
      req.userId = await userOf(this.db, token, String(req.headers['x-device'] ?? ''));
    } catch {
      throw new UnauthorizedException();
    }
    return true;
  }
}

export const str = (v: unknown, max: number, min = 1): string => {
  if (typeof v !== 'string' || v.trim().length < min || v.length > max)
    throw new BadRequestException(`Expected ${min}-${max} characters`);
  return v;
};

const STICKERS = ['laugh','cry','tea','shock','hype','sleep','cool','dance','facepalm','love','gg','boss','cowboy','gamer','king','chef','boxer','beach','flex','rage','nope','run','party','bloop_typing', 'bloop_tea', 'bloop_cool', 'bloop_dance', 'bloop_facepalm', 'bloop_cry', 'bloop_hype', 'bloop_shock', 'bloop_glow', 'frog_blink','bloop_laugh','bloop_love','bloop_surprised','bloop_shy','frog_laugh','frog_cry','frog_love','frog_gg','frog_hype','frog_shock','frog_tea','frog_cool','frog_dance','frog_facepalm','frog_sleep','frog_chill','frog_front','frog_hop','frog_side','frog_snack','frog_turn','bloop_frozen','bloop_happy','bloop_lost','bloop_party','bloop_pipe','bloop_sad','bloop_sleepy','bloop_wink','cat_happy','cat_love','cat_sleep','cat_cry','cat_cool','cat_shock','ghost_joy','ghost_wow','ghost_sleep','food_pizza','food_taco','food_donut','game_pad','game_wow','game_dice'];
export const sticker = (v: unknown) => (typeof v === 'string' && STICKERS.includes(v) ? v : null);

const FX = ['rainbow','neon','shine','sparkle','wave','fire','ice','glitch','shake','typewriter','gradient','spoiler'];

/** Effects are data only: a known name plus a non-overlapping range. */
export function effects(v: unknown, length: number, max = 5) {
  if (v === undefined) return [];
  if (!Array.isArray(v) || v.length > max) throw new BadRequestException(`At most ${max} effects`);
  let at = 0;
  return [...v].sort((a, b) => a?.start - b?.start).map((e) => {
    const { start, end, fx } = e ?? {};
    if (!FX.includes(fx) || !Number.isInteger(start) || !Number.isInteger(end) || start < at || end <= start || end > length)
      throw new BadRequestException('Bad effect');
    at = end;
    return { start, end, fx };
  });
}

/** Empty, or 2 to 6 short options. */
export function poll(v: unknown): string[] {
  if (v === undefined || (Array.isArray(v) && !v.length)) return [];
  if (!Array.isArray(v) || v.length < 2 || v.length > 6) throw new BadRequestException('A poll needs 2-6 options');
  return v.map((o) => str(o, 80).trim());
}

/** Only https links without embedded credentials. */
export function link(v: unknown): string | null {
  if (!v) return null;
  try {
    const u = new URL(str(v, 500));
    if (u.protocol === 'https:' && !u.username && !u.password) return u.href;
  } catch {}
  throw new BadRequestException('Links must be https');
}

export const flair = (v: unknown) =>
  typeof v === 'string' && ['Question', 'Discussion', 'News', 'Meme', 'AMA'].includes(v) ? v : null;

/** Publish time: now, or up to 30 days ahead. */
export function publishAt(hours: unknown): Date {
  const h = hours ?? 0;
  if (typeof h !== 'number' || !Number.isInteger(h) || h < 0 || h > 720) throw new BadRequestException('Bad schedule');
  return new Date(Date.now() + h * 3600000);
}

export const AVATAR_LIMITS = [6, 8, 8, 6, 6, 5, 8, 8, 7, 6, 8];

export function avatar(v: unknown): number[] {
  if (!Array.isArray(v) || v.length !== AVATAR_LIMITS.length || !v.every((n, i) => Number.isInteger(n) && n >= 0 && n < AVATAR_LIMITS[i]))
    throw new BadRequestException('Bad avatar');
  return v;
}

/** Tells someone about a reply or award, unless it was their own act or they muted that kind. */
export async function notify(db: Db, userId: string, actorId: string, kind: 'reply' | 'award' | 'mention' | 'follow' | 'keyword' | 'mod' | 'post' | 'gift' | 'invite' | 'convinced' | 'outcome', postId?: string) {
  if (userId === actorId) return;
  const [to, from] = await Promise.all([
    db.user.findUnique({ where: { id: userId } }),
    db.user.findUnique({ where: { id: actorId } }),
  ]);
  // Nobody hears from a person they blocked.
  if (to && from && (await db.block.count({ where: { blockerId: userId, blocked: from.username } }))) return;
  if (to && from && !to.muted.includes(kind) && (kind === 'mod' || (!(to.quietUntil && to.quietUntil > new Date()) && !inQuietHours(to.quietFrom, to.quietTo)))) await db.notice.create({ data: { userId, kind, actor: from.username, postId } });
}

/** Lowercase words only, without Arabic vowel marks or tatweel. */
const plain = (s: string) => ` ${s.toLowerCase().replace(/[\u064B-\u065F\u0640]/g, '').split(/[^\p{L}\p{N}]+/u).filter(Boolean).join(' ')} `;

/** A pond's AutoMod list: at most 100 short words or phrases. */
export function words(v: unknown): string[] {
  if (!Array.isArray(v) || v.length > 100) throw new BadRequestException('At most 100 words');
  return [...new Set(v.map((w) => plain(str(w, 40, 0)).trim()).filter(Boolean))];
}

export function automod(blocked: string[], ...texts: string[]) {
  if (texts.some((t) => blocked.some((w) => plain(t).includes(` ${w} `))))
    throw new BadRequestException('AutoMod: this pond does not allow one of those words');
}

/** Glow needed for each name effect, and for avatar frames 0 to 4. */
export const NAME_FX: Record<string, number> = { neon: 0, gradient: 0, shine: 10, sparkle: 50, rainbow: 50, fire: 200, ice: 200, glitch: 1000 };
export const FRAME_GLOW = [0, 10, 50, 200, 1000];

export function style(nameFx: unknown, frame: unknown, glow: number) {
  const fx = nameFx == null ? null : String(nameFx);
  if (fx !== null && !(Object.hasOwn(NAME_FX, fx) && glow >= NAME_FX[fx])) throw new BadRequestException('Effect is locked');
  if (typeof frame !== 'number' || !Number.isInteger(frame) || !(frame >= 0 && glow >= FRAME_GLOW[frame])) throw new BadRequestException('Frame is locked');
  return { nameFx: fx, frame };
}

/** Extra Glow: 3 for each person a reply convinced. */
export const convincedGlow = async (db: Db, userId: string) =>
  3 * (await db.convinced.count({ where: { comment: { authorId: userId, deleted: false, post: { removed: null } } } }));

export async function glowOf(db: Db, userId: string) {
  const [posts, comments, convinced] = await Promise.all([
    db.vote.aggregate({ _sum: { value: true }, where: { post: { authorId: userId, removed: null } } }),
    db.commentVote.aggregate({ _sum: { value: true }, where: { comment: { authorId: userId, post: { removed: null } } } }),
    convincedGlow(db, userId),
  ]);
  return (posts._sum.value ?? 0) + (comments._sum.value ?? 0) + convinced;
}

/** Up to 5 different @usernames; an email address is not a mention. */
export const mentions = (text: string) =>
  [...new Set([...text.matchAll(/(?<![\p{L}\p{N}_@.])@([a-z0-9_]{3,20})(?![a-z0-9_])/giu)].map((m) => m[1].toLowerCase()))].slice(0, 5);

export async function notifyMentions(db: Db, text: string, actorId: string, skip?: string, postId?: string): Promise<string[]> {
  const names = mentions(text);
  if (!names.length) return [];
  const users = await db.user.findMany({ where: { username: { in: names }, deleteAt: null, pausedAt: null } });
  for (const u of users) if (u.id !== skip) await notify(db, u.id, actorId, 'mention', postId);
  return users.map((u) => u.id);
}

/** When a poll closes: never, or 1, 3 or 7 days after it is published. */
export function pollEnd(days: unknown, from: Date): Date | null {
  const d = days ?? 0;
  if (typeof d !== 'number' || ![0, 1, 3, 7].includes(d)) throw new BadRequestException('Bad poll duration');
  return d ? new Date(from.getTime() + d * 864e5) : null;
}

/** Image descriptions, in the same order as the images. */
export function altTexts(v: unknown): string[] {
  if (v === undefined) return [];
  if (!Array.isArray(v) || v.length > 4) throw new BadRequestException('At most 4 descriptions');
  return v.map((x) => str(x, 200, 0).trim());
}

/** Optional ISO dates from a search; never reaches past now. */
export function dateRange(from: unknown, to: unknown, now = new Date()) {
  const read = (v: unknown) => {
    if (!v) return undefined;
    const d = new Date(str(v, 40));
    if (Number.isNaN(d.getTime())) throw new BadRequestException('Bad date');
    return d;
  };
  const gte = read(from), end = read(to);
  if (gte && end && gte > end) throw new BadRequestException('The start date is after the end date');
  return { gte, lte: end && end < now ? end : now };
}

/** True inside a daily window given in UTC minutes; the window may pass midnight. */
export function inQuietHours(from: number | null, to: number | null, now = new Date()) {
  if (from == null || to == null || from === to) return false;
  const m = now.getUTCHours() * 60 + now.getUTCMinutes();
  return from < to ? m >= from && m < to : m >= from || m < to;
}

export function scoreHidden(createdAt: Date, hours: number, now = new Date()) {
  return now.getTime() - createdAt.getTime() < hours * 3600000;
}

export function oldEnough(birthDate: Date, age: number, now = new Date()) {
  const limit = new Date(now);
  limit.setFullYear(limit.getFullYear() - age);
  return birthDate <= limit;
}

/** The choices of one vote: at least one, no repeats, more than one only if allowed. */
export function pollChoices(v: unknown, count: number, multi: boolean): number[] {
  const list = Array.isArray(v) ? v : [v];
  if (!list.length || (!multi && list.length > 1) || new Set(list).size !== list.length
      || !list.every((n) => Number.isInteger(n) && n >= 0 && n < count)) throw new BadRequestException('Bad option');
  return list as number[];
}

/** Which keyword lists match a text, by whole words. */
export const hasKeyword = (keywords: string[], text: string) => keywords.some((w) => plain(text).includes(` ${w} `));

export async function notifyKeywords(db: Db, pondId: string, text: string, actorId: string, skip: string[], postId?: string) {
  // An ordinary post is not readable by everyone, so only the author's followers are told about one.
  const fans = pondId === PROFILE ? (await db.follow.findMany({ where: { followed: (await db.user.findUniqueOrThrow({ where: { id: actorId } })).username } })).map((f) => f.followerId) : null;
  const people = await db.user.findMany({ where: { id: { notIn: [actorId, ...skip], ...(fans ? { in: fans } : {}) }, keywords: { isEmpty: false },
    deleteAt: null, pausedAt: null, memberships: { some: { pondId, banned: false } } }, select: { id: true, keywords: true }, take: 1000 });
  for (const u of people) if (hasKeyword(u.keywords, text)) await notify(db, u.id, actorId, 'keyword', postId);
}

/** Options may have a picture each: none at all, or one slot per option. */
export function pollPictures(v: unknown, count: number, name: (x: unknown) => string | null): string[] {
  if (v === undefined || (Array.isArray(v) && !v.length)) return [];
  if (!Array.isArray(v) || v.length !== count) throw new BadRequestException('One picture slot per option');
  return v.map((x) => name(x) ?? '');
}

/** When a message disappears: never, or after 1, 24 or 168 hours. */
export const vanishAt = (hours: number, now = new Date()) => (hours ? new Date(now.getTime() + hours * 3600000) : null);

export async function purgeMessages(db: Db) {
  // Reported messages stay until moderators have seen them.
  const held = (await db.messageReport.findMany({ select: { messageId: true } })).map((r) => r.messageId);
  await db.message.deleteMany({ where: { expiresAt: { lte: new Date() }, id: { notIn: held } } });
}

/** Kept in Post.removed while a moderator has not yet decided, so every public query already leaves it out. */
export const PENDING = 'PENDING_APPROVAL';

/** Tells people about a post that has just become visible. */
export async function announce(db: Db, p: { id: string; pondId: string; authorId: string; text: string }) {
  const mentioned = await notifyMentions(db, p.text, p.authorId, undefined, p.id);
  await notifyKeywords(db, p.pondId, p.text, p.authorId, mentioned, p.id);
  const author = await db.user.findUnique({ where: { id: p.authorId } });
  if (!author) return;
  const rows = await db.follow.findMany({ where: { followed: author.username, bell: true, followerId: { notIn: mentioned } }, take: 500 });
  const blocked = new Set((await db.block.findMany({ where: { blockerId: p.authorId } })).map((b) => b.blocked));
  const people = await db.user.findMany({ where: { id: { in: rows.map((x) => x.followerId) } }, select: { id: true, username: true } });
  for (const u of people) if (!blocked.has(u.username)) await notify(db, u.id, p.authorId, 'post', p.id);
}

/** Sends mentions, keyword and bell notices for scheduled posts once their time has come. */
export async function announceDue(db: Db) {
  const due = await db.post.findMany({ where: { announceLater: true, removed: null, createdAt: { lte: new Date() } }, orderBy: { createdAt: 'asc' }, take: 100 });
  for (const p of due) {
    // Claimed first, so two servers never send the same notices.
    if ((await db.post.updateMany({ where: { id: p.id, announceLater: true }, data: { announceLater: false } })).count) await announce(db, p);
  }
}

/** The place of ordinary posts, which belong to no community. */
export const PROFILE = '~me';

/**
 * What this person may read. Community posts: public ponds, plus private ponds they belong to.
 * Ordinary posts: their own, those of people they follow, and of people those follow.
 */
export async function readable(db: Db, userId: string) {
  const pond = { pond: userId ? { OR: [{ private: false }, { members: { some: { userId, banned: false } } }] } : { private: false } };
  if (!userId) return { AND: [pond, { pondId: { not: PROFILE } }] };
  const me = await db.user.findUnique({ where: { id: userId }, select: { username: true } });
  const first = (await db.follow.findMany({ where: { followerId: userId }, select: { followed: true } })).map((f) => f.followed);
  const friends = await db.user.findMany({ where: { username: { in: first } }, select: { id: true } });
  const second = await db.follow.findMany({ where: { followerId: { in: friends.map((u) => u.id) } }, select: { followed: true }, take: 5000 });
  const names = [...new Set([...first, ...second.map((f) => f.followed)])];
  // Someone who blocked this person is not shown to them through a friend.
  const blockers = (await db.block.findMany({ where: { blocked: me?.username ?? '' }, select: { blockerId: true } })).map((x) => x.blockerId);
  return { AND: [pond, { OR: [{ pondId: { not: PROFILE } }, { authorId: userId }, { authorId: { notIn: blockers }, author: { username: { in: names } } }] }] };
}

/** Whether this person may open one post. */
export async function canRead(db: Db, userId: string, postId: string) {
  return (await db.post.count({ where: { id: postId, AND: [await readable(db, userId)] } })) > 0;
}

/** The signed-in person on a public route, or '' for a visitor. */
export async function viewer(db: Db, req: any): Promise<string> {
  const token = String(req.headers.authorization ?? '').replace('Bearer ', '');
  return token ? userOf(db, token, String(req.headers['x-device'] ?? '')).catch(() => '') : '';
}
