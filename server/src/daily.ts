import { Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Auth, Db, str, viewer } from './core';

const DAY = 86400000;
const today = () => new Date().toISOString().slice(0, 10);

/** One shared topic a day. Replies are deleted when the day ends (UTC). */
@Controller('daily')
export class DailyApi {
  constructor(private db: Db) {}

  @Get()
  async list(@Req() r: any) {
    const day = today(), me = await viewer(this.db, r);
    await this.db.dailyReply.deleteMany({ where: { day: { lt: day } } });
    // Blocks hide replies in both directions.
    const mine = me ? await this.db.user.findUnique({ where: { id: me } }) : null;
    const blocked = mine ? (await this.db.block.findMany({ where: { blockerId: mine.id } })).map((b) => b.blocked) : [];
    const blockers = mine ? (await this.db.block.findMany({ where: { blocked: mine.username } })).map((b) => b.blockerId) : [];
    const rows = await this.db.dailyReply.findMany({
      where: { day, userId: { notIn: blockers }, user: { username: { notIn: blocked }, deleteAt: null, pausedAt: null, suspendedAt: null } },
      orderBy: { createdAt: 'desc' }, take: 200, include: { user: { select: { username: true } } },
    });
    return { number: Math.floor(Date.now() / DAY), endsAt: new Date(Date.parse(day) + DAY),
      replies: rows.map((x) => ({ username: x.user.username, text: x.text, createdAt: x.createdAt })) };
  }

  /** One reply a day; sending again replaces it and an empty text removes it. */
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @Post() @UseGuards(Auth)
  async reply(@Req() r: any, @Body() b: any) {
    const key = { day: today(), userId: r.userId as string };
    const text = str(b.text, 300, 0).trim();
    if (!text) await this.db.dailyReply.deleteMany({ where: key });
    else await this.db.dailyReply.upsert({ where: { day_userId: key }, create: { ...key, text }, update: { text } });
    return { ok: true };
  }
}
