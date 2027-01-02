import { BadRequestException, Body, Controller, Get, Post, Req, UnauthorizedException, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { createCipheriv, createDecipheriv, createHash, createHmac, randomBytes, timingSafeEqual } from 'crypto';
import { Auth, Db, str } from './core';
import { confirmOwner } from './confirm';

const A = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
const sha = (v: string) => createHash('sha256').update(v).digest('hex');
const fails = new Map<string, { n: number; until: number }>();

const boxKey = () => createHash('sha256').update('totp:' + (process.env.TOTP_KEY || process.env.JWT_SECRET)).digest();
export function seal(secret: string) {
  const iv = randomBytes(12), c = createCipheriv('aes-256-gcm', boxKey(), iv);
  const data = Buffer.concat([c.update(secret), c.final()]);
  return [iv, c.getAuthTag(), data].map((x) => x.toString('base64')).join('.');
}
export function unseal(value: string) {
  if (!value.includes('.')) return value; // saved before encryption
  const [iv, tag, data] = value.split('.').map((x) => Buffer.from(x, 'base64'));
  const d = createDecipheriv('aes-256-gcm', boxKey(), iv, { authTagLength: 16 });
  d.setAuthTag(tag);
  return Buffer.concat([d.update(data), d.final()]).toString();
}

export function totpAt(secret: string, step: number) {
  const bits = [...secret].map((c) => A.indexOf(c).toString(2).padStart(5, '0')).join('');
  const key = Buffer.from(bits.match(/.{8}/g)!.map((b) => parseInt(b, 2)));
  const msg = Buffer.alloc(8);
  msg.writeBigUInt64BE(BigInt(step));
  const h = createHmac('sha1', key).update(msg).digest();
  return String((h.readUInt32BE(h[19] & 15) & 0x7fffffff) % 1e6).padStart(6, '0');
}

/** The matching 30s step, allowing one step of clock drift and never one already used. */
function match(secret: string, code: string, last: number) {
  const now = Math.floor(Date.now() / 30000);
  return [now - 1, now, now + 1].find((s) => s > last && code.length === 6 && timingSafeEqual(Buffer.from(totpAt(secret, s).padEnd(6)), Buffer.from(code.replace(/[^0-9]/g, '0'))));
}

/** Throws unless the account has 2FA off, or the code (app or recovery) is right. */
export async function secondStep(db: Db, u: { id: string; totp: string | null; totpStep: number; recovery: string[] }, value: unknown) {
  if (!u.totp) return;
  const code = typeof value === 'string' ? value.replace(/[\s-]/g, '').toLowerCase() : '';
  if (!code) throw new UnauthorizedException('Enter your two-factor code');
  const f = fails.get(u.id);
  if (f && f.n >= 5 && f.until > Date.now()) throw new UnauthorizedException('Too many tries. Wait 5 minutes');
  const step = match(unseal(u.totp), code, u.totpStep);
  if (step !== undefined) {
    // Conditional update so the same code cannot be used twice at once.
    if ((await db.user.updateMany({ where: { id: u.id, totpStep: { lt: step } }, data: { totpStep: step } })).count) return void fails.delete(u.id);
  } else if (u.recovery.includes(sha(code))) {
    if ((await db.user.updateMany({ where: { id: u.id, recovery: { has: sha(code) } }, data: { recovery: u.recovery.filter((x) => x !== sha(code)) } })).count) return void fails.delete(u.id);
  }
  fails.set(u.id, { n: f && f.until > Date.now() ? f.n + 1 : 1, until: Date.now() + 300000 });
  throw new UnauthorizedException('Wrong two-factor code');
}

@Controller('account/2fa')
@UseGuards(Auth)
export class TotpApi {
  constructor(private db: Db) {}

  private async user(id: string, proof?: unknown) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id } });
    if (proof !== undefined) await confirmOwner(u, proof, new BadRequestException('Could not confirm it is you'));
    return u;
  }

  @Get()
  async status(@Req() r: any) {
    const u = await this.user(r.userId);
    return { on: !!u.totp, recoveryLeft: u.recovery.length };
  }

  @Post('setup') @Throttle({ default: { limit: 5, ttl: 60000 } })
  async setup(@Req() r: any, @Body() b: any) {
    const u = await this.user(r.userId, b ?? {});
    if (u.totp) throw new BadRequestException('Already on');
    const secret = [...randomBytes(32)].map((x) => A[x & 31]).join('');
    await this.db.user.update({ where: { id: u.id }, data: { totpPending: seal(secret) } });
    return { secret, url: `otpauth://totp/Glowpond:${u.username}?secret=${secret}&issuer=Glowpond` };
  }

  @Post('enable') @Throttle({ default: { limit: 5, ttl: 60000 } })
  async enable(@Req() r: any, @Body() b: any) {
    const u = await this.user(r.userId);
    const step = u.totpPending ? match(unseal(u.totpPending), str(b.code, 6, 6), 0) : undefined;
    if (step === undefined) throw new BadRequestException('Wrong code');
    const codes = Array.from({ length: 8 }, () => randomBytes(5).toString('hex'));
    await this.db.user.update({ where: { id: u.id }, data: { totp: u.totpPending, totpPending: null, totpStep: step, recovery: codes.map(sha) } });
    return { codes };
  }

  /** Replaces all recovery codes. Needs proof of ownership and a current code. */
  @Post('recovery') @Throttle({ default: { limit: 5, ttl: 60000 } })
  async renew(@Req() r: any, @Body() b: any) {
    const u = await this.user(r.userId, b ?? {});
    if (!u.totp) throw new BadRequestException('Two-factor sign-in is off');
    try { await secondStep(this.db, u, b.code); } catch (e: any) { throw new BadRequestException(e.message); }
    const codes = Array.from({ length: 8 }, () => randomBytes(5).toString('hex'));
    await this.db.user.update({ where: { id: u.id }, data: { recovery: codes.map(sha) } });
    return { codes };
  }

  @Post('disable') @Throttle({ default: { limit: 5, ttl: 60000 } })
  async disable(@Req() r: any, @Body() b: any) {
    const u = await this.user(r.userId, b ?? {});
    try { await secondStep(this.db, u, b.code); } catch (e: any) { throw new BadRequestException(e.message); }
    await this.db.user.update({ where: { id: u.id }, data: { totp: null, totpPending: null, recovery: [] } });
    return { ok: true };
  }
}
