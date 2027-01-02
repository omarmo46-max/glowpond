import { Body, Controller, Get, HttpException, Post, Req, UseGuards } from '@nestjs/common';
import { createHash } from 'crypto';
import { Auth, Db } from './core';

/** Raise this when the terms or privacy text changes: everyone is asked again. */
export const TERMS_VERSION = 1;

@Controller('me/consent')
@UseGuards(Auth)
export class ConsentApi {
  constructor(private db: Db) {}

  @Get()
  async state(@Req() r: any) {
    const done = await this.db.consent.findUnique({ where: { userId_version: { userId: r.userId, version: TERMS_VERSION } } });
    return { version: TERMS_VERSION, needed: !done };
  }

  @Post()
  async accept(@Req() r: any, @Body() b: any) {
    if (b.version !== TERMS_VERSION) throw new HttpException('The terms changed, open them again', 409);
    const key = { userId: r.userId, version: TERMS_VERSION };
    await this.db.consent.upsert({ where: { userId_version: key }, create: key, update: {} });
    return { ok: true };
  }
}

const recent = new Map<string, number[]>();

/** Refuses the same text from the same person more than `max` times a minute. */
export function flood(userId: string, kind: string, text: unknown, max = 2, now = Date.now()) {
  if (typeof text !== 'string' || !text.trim()) return;
  const key = createHash('sha256').update(`${userId}\n${kind}\n${text.trim().toLowerCase()}`).digest('hex');
  const times = (recent.get(key) ?? []).filter((t) => now - t < 60000);
  if (times.length >= max) throw new HttpException('You just sent that. Wait a minute.', 429);
  recent.set(key, [...times, now]);
  // Keeps memory bounded on a busy server.
  if (recent.size > 5000) for (const [k, v] of recent) if (now - v[v.length - 1] >= 60000) recent.delete(k);
}

/** Deletes data that is no longer needed. Login tokens live 7 days, so month-old sessions are dead. */
export async function retention(db: Db, now = Date.now()) {
  const before = (days: number) => new Date(now - days * 86400000);
  await db.session.deleteMany({ where: { lastAt: { lt: before(30) } } });
  await db.resetCode.deleteMany({ where: { expiresAt: { lt: new Date(now) } } });
  await db.verifyCode.deleteMany({ where: { expiresAt: { lt: new Date(now) } } });
  await db.notice.deleteMany({ where: { createdAt: { lt: before(90) } } });
  await db.clientError.deleteMany({ where: { createdAt: { lt: before(30) } } });
  await db.complaint.deleteMany({ where: { done: true, createdAt: { lt: before(180) } } });
  await db.adminLog.deleteMany({ where: { createdAt: { lt: before(365) } } });
}
