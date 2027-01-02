import { BadRequestException, Body, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Admin } from './admin';
import { Auth, Db, readable, str } from './core';

@Controller()
@UseGuards(Auth)
export class ContestApi {
  constructor(private db: Db) {}

  /** Newest first. Only public-pond posts take part, and votes after the end do not count. */
  @Get('contests')
  async list(@Req() r: any) {
    const contests = await this.db.contest.findMany({ orderBy: { createdAt: 'desc' }, take: 20, include: { entries: true } });
    return Promise.all(contests.map(async (c) => {
      const posts = await this.db.post.findMany({
        where: { id: { in: c.entries.map((e) => e.postId) }, removed: null, archivedAt: null, AND: [await readable(this.db, '')], author: { deleteAt: null, pausedAt: null } },
        include: { author: { select: { username: true } }, votes: { where: { createdAt: { lte: c.endsAt } }, select: { value: true } } },
      });
      const entries = posts.map((p) => ({ id: p.id, author: p.author.username, pond: p.pondId, text: p.text.slice(0, 120), score: p.votes.reduce((s, v) => s + v.value, 0) }))
        .sort((a, b) => b.score - a.score).slice(0, 20);
      return { id: c.id, title: c.title, since: c.createdAt, endsAt: c.endsAt, open: c.endsAt > new Date(), entered: c.entries.some((e) => e.userId === r.userId), entries };
    }));
  }

  @Post('admin/contests') @UseGuards(Admin)
  async create(@Body() b: any) {
    const title = str(b.title, 80).trim();
    if (!title || !Number.isInteger(b.days) || b.days < 1 || b.days > 60) throw new BadRequestException('Title and 1 to 60 days');
    await this.db.contest.create({ data: { title, endsAt: new Date(Date.now() + b.days * 864e5) } });
    return { ok: true };
  }

  /** One entry each, written after the contest began; entering again replaces it. */
  @Post('contests/:id/enter')
  async enter(@Req() r: any, @Param('id') contestId: string, @Body() b: any) {
    const c = await this.db.contest.findUnique({ where: { id: contestId } });
    if (!c) throw new NotFoundException();
    if (c.endsAt <= new Date()) throw new ForbiddenException('This contest has ended');
    const p = await this.db.post.findFirst({ where: { id: str(b.postId, 60), authorId: r.userId, removed: null, archivedAt: null, repostOf: null,
      createdAt: { gte: c.createdAt, lte: new Date() }, AND: [await readable(this.db, '')] } });
    if (!p) throw new BadRequestException('Pick a post of yours, in a public pond, written after the contest began');
    const key = { contestId, userId: r.userId };
    await this.db.contestEntry.upsert({ where: { contestId_userId: key }, create: { ...key, postId: p.id }, update: { postId: p.id } });
    return { ok: true };
  }
}
