import { BadRequestException, Body, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Auth, Db, str, viewer } from './core';

const DAY = 86400000;

/** Time capsules: a prediction sealed until a date, then judged by everyone. */
@Controller('capsules')
export class CapsuleApi {
  constructor(private db: Db) {}

  /** Who this person blocked and who blocked them. */
  private async hidden(me: string | undefined) {
    if (!me) return [];
    const u = await this.db.user.findUniqueOrThrow({ where: { id: me } });
    const mine = await this.db.block.findMany({ where: { blockerId: me } });
    const theirs = await this.db.block.findMany({ where: { blocked: u.username } });
    const named = await this.db.user.findMany({ where: { username: { in: mine.map((b) => b.blocked) } }, select: { id: true } });
    return [...named.map((x) => x.id), ...theirs.map((b) => b.blockerId)];
  }

  @Get()
  async list(@Req() r: any) {
    const me = await viewer(this.db, r);
    const rows = await this.db.capsule.findMany({
      where: { userId: { notIn: await this.hidden(me) }, user: { deleteAt: null, pausedAt: null, suspendedAt: null } },
      orderBy: { createdAt: 'desc' }, take: 100,
      include: { user: { select: { username: true } }, votes: { select: { userId: true, yes: true } } },
    });
    const now = new Date();
    return rows.map((c) => {
      const open = c.openAt <= now;
      // Sealed words never leave the server, except to the person who wrote them.
      return { id: c.id, username: c.user.username, createdAt: c.createdAt, openAt: c.openAt, open,
        text: open || c.userId === me ? c.text : '',
        yes: c.votes.filter((v) => v.yes).length, no: c.votes.filter((v) => !v.yes).length,
        mine: c.votes.find((v) => v.userId === me)?.yes ?? null };
    });
  }

  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Post() @UseGuards(Auth)
  async create(@Req() r: any, @Body() b: any) {
    const text = str(b.text, 500).trim();
    const openAt = new Date(String(b.openAt));
    const wait = openAt.getTime() - Date.now();
    if (!text || !(wait >= DAY / 2 && wait <= 366 * DAY)) throw new BadRequestException('Pick a date between tomorrow and one year');
    if ((await this.db.capsule.count({ where: { userId: r.userId, openAt: { gt: new Date() } } })) >= 10) throw new ForbiddenException('At most 10 sealed capsules');
    await this.db.capsule.create({ data: { userId: r.userId, text, openAt } });
    return { ok: true };
  }

  private async one(id: string, me: string) {
    const c = await this.db.capsule.findUnique({ where: { id } });
    if (!c || (await this.hidden(me)).includes(c.userId)) throw new NotFoundException();
    return c;
  }

  /** Did it happen? Only after opening, and not by its author. */
  @Post(':id/vote') @UseGuards(Auth)
  async vote(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const c = await this.one(id, r.userId);
    if (c.openAt > new Date() || c.userId === r.userId || typeof b.yes !== 'boolean') throw new ForbiddenException();
    const key = { capsuleId: id, userId: r.userId as string };
    await this.db.capsuleVote.upsert({ where: { capsuleId_userId: key }, create: { ...key, yes: b.yes }, update: { yes: b.yes } });
    return { ok: true };
  }

  @Post(':id/delete') @UseGuards(Auth)
  async remove(@Req() r: any, @Param('id') id: string) {
    await this.db.capsule.deleteMany({ where: { id, userId: r.userId } });
    return { ok: true };
  }

  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @Post(':id/report') @UseGuards(Auth)
  async report(@Req() r: any, @Param('id') id: string) {
    const c = await this.one(id, r.userId);
    // Sealed words cannot be read, so they cannot be reported yet.
    if (c.openAt > new Date()) throw new ForbiddenException();
    const key = { capsuleId: id, reporterId: r.userId as string };
    await this.db.capsuleReport.upsert({ where: { capsuleId_reporterId: key }, create: { ...key, reason: 'abuse' }, update: {} });
    return { ok: true };
  }
}
