import { Body, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, glowOf, notify, str, PROFILE, canRead, readable } from './core';

@Controller()
export class PondApi {
  constructor(private db: Db) {}

  @Post('ponds/:pond/invite') @UseGuards(Auth)
  async invite(@Req() r: any, @Param('pond') pondId: string, @Body() b: any) {
    await this.staff(r.userId, pondId);
    const userId = await this.user(b.username);
    const key = { userId_pondId: { userId, pondId } };
    const m = await this.db.membership.findUnique({ where: key });
    if (m?.banned) throw new ForbiddenException('They are banned from this pond');
    if (m) throw new ForbiddenException('Already a member');
    const [me, them] = await Promise.all([r.userId, userId].map((id) => this.db.user.findUniqueOrThrow({ where: { id } })));
    if (await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: them.username }, { blockerId: them.id, blocked: me.username }] } }))
      throw new ForbiddenException('You cannot invite this person');
    await this.db.pondInvite.upsert({ where: key, create: { userId, pondId }, update: {} });
    await notify(this.db, userId, r.userId, 'invite');
    return { ok: true };
  }

  @Get('me/pond-invites') @UseGuards(Auth)
  async invites(@Req() r: any) {
    const rows = await this.db.pondInvite.findMany({ where: { userId: r.userId }, orderBy: { createdAt: 'desc' }, take: 50 });
    return rows.map((x) => ({ pond: x.pondId }));
  }

  @Post('me/pond-invites/:pond') @UseGuards(Auth)
  async answer(@Req() r: any, @Param('pond') pondId: string, @Body() b: any) {
    const key = { userId_pondId: { userId: r.userId, pondId } };
    if (!(await this.db.pondInvite.findUnique({ where: key }))) throw new NotFoundException('No such invite');
    if (b.accept === true) {
      const pond = await this.db.pond.findUniqueOrThrow({ where: { name: pondId } });
      const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
      const age = (Date.now() - u.birthDate.getTime()) / (365.25 * 864e5);
      if (pond.minAge > 13 && age < pond.minAge) throw new ForbiddenException(`This pond is for ages ${pond.minAge} and up`);
      // An existing row (for example a ban) is never overwritten.
      await this.db.membership.upsert({ where: key, create: { userId: r.userId, pondId }, update: {} });
    }
    await this.db.pondInvite.deleteMany({ where: { userId: r.userId, pondId } });
    return { ok: true };
  }

  /** Ponds worth joining: the busiest ones this person is not in (or banned from). */
  @Get('ponds/suggested') @UseGuards(Auth)
  async suggested(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    const age = Math.floor((Date.now() - u.birthDate.getTime()) / (365.25 * 864e5));
    const list = await this.db.pond.findMany({
      where: { name: { not: '~me' }, private: false, closed: false, minAge: { lte: age }, members: { none: { userId: r.userId } } },
      orderBy: [{ members: { _count: 'desc' } }, { name: 'asc' }], take: 10,
      select: { name: true, rules: true, _count: { select: { members: { where: { banned: false } } } } },
    });
    return list.map((p) => ({ name: p.name, about: p.rules.slice(0, 140), members: p._count.members }));
  }

  @Get('ponds')
  async list() {
    return (await this.db.pond.findMany({ where: { name: { not: PROFILE } }, orderBy: { name: 'asc' } })).map((p) => ({ name: p.name, rules: p.rules }));
  }

  private async staff(userId: string, pondId: string) {
    const m = await this.db.membership.findUnique({ where: { userId_pondId: { userId, pondId } } });
    if (!m || m.banned || m.role === 'MEMBER') throw new ForbiddenException('Moderators only');
    return m.role;
  }

  private async user(name: unknown) {
    const u = await this.db.user.findUnique({ where: { username: str(name, 20).toLowerCase() } });
    if (!u) throw new NotFoundException('No such user');
    return u.id;
  }

  /** Members only, so the list is not public. */
  @Get('ponds/:pond/members') @UseGuards(Auth)
  async people(@Req() r: any, @Param('pond') pondId: string) {
    if (pondId === PROFILE) throw new ForbiddenException('Not a community');
    const me = await this.db.membership.findUnique({ where: { userId_pondId: { userId: r.userId, pondId } } });
    if (!me || me.banned) throw new ForbiddenException('Join the pond first');
    const rows = await this.db.membership.findMany({ where: { pondId, banned: false }, include: { user: { select: { username: true } } }, orderBy: [{ role: 'asc' }, { joinedAt: 'asc' }], take: 200 });
    const pond = await this.db.pond.findUniqueOrThrow({ where: { name: pondId } });
    return { closed: pond.closed, members: rows.map((m) => ({ username: m.user.username, role: m.role })) };
  }

  @Post('ponds/:pond/owner') @UseGuards(Auth)
  async transfer(@Req() r: any, @Param('pond') pondId: string, @Body() b: any) {
    if ((await this.staff(r.userId, pondId)) !== 'OWNER') throw new ForbiddenException('Owner only');
    const userId = await this.user(b.username);
    const key = { userId_pondId: { userId, pondId } };
    const target = await this.db.membership.findUnique({ where: key });
    const heir = await this.db.user.findUniqueOrThrow({ where: { id: userId } });
    if (userId === r.userId || !target || target.banned || heir.deleteAt || heir.pausedAt || heir.suspendedAt) throw new ForbiddenException('Pick another member');
    await this.db.$transaction([
      this.db.membership.update({ where: key, data: { role: 'OWNER' } }),
      this.db.membership.update({ where: { userId_pondId: { userId: r.userId, pondId } }, data: { role: 'MODERATOR', modSince: new Date() } }),
    ]);
    return { ok: true };
  }

  @Post('ponds/:pond/close') @UseGuards(Auth)
  async close(@Req() r: any, @Param('pond') name: string, @Body() b: any) {
    if ((await this.staff(r.userId, name)) !== 'OWNER') throw new ForbiddenException('Owner only');
    await this.db.pond.update({ where: { name }, data: { closed: b.closed === true } });
    return { ok: true };
  }

  /** Moderator notes are only sent to moderators. */
  @Get('ponds/:pond/hub') @UseGuards(Auth)
  async hub(@Req() r: any, @Param('pond') name: string) {
    // Ordinary posts live in a hidden pond; its top list would name people the reader cannot see.
    if (name === PROFILE) throw new ForbiddenException('Not a community');
    const pond = await this.db.pond.findUnique({ where: { name } });
    if (!pond) throw new NotFoundException('No such pond');
    const me = await this.db.membership.findUnique({ where: { userId_pondId: { userId: r.userId, pondId: name } } });
    const staff = !!me && !me.banned && me.role !== 'MEMBER';
    if (pond.private && (!me || me.banned)) throw new ForbiddenException('This pond is private');
    // Top members by votes on their posts in this pond.
    // Paused and deleted accounts stay hidden here too, and scheduled posts do not count yet.
    const posts = await this.db.post.findMany({ where: { pondId: name, removed: null, archivedAt: null, createdAt: { lte: new Date() }, author: { deleteAt: null, pausedAt: null } }, orderBy: { createdAt: 'desc' }, take: 500, select: { author: { select: { username: true } }, votes: { select: { value: true } } } });
    const glow = new Map<string, number>();
    for (const p of posts) glow.set(p.author.username, (glow.get(p.author.username) ?? 0) + p.votes.reduce((s, v) => s + v.value, 0));
    const top = [...glow].filter(([, g]) => g > 0).sort((a, b) => b[1] - a[1]).slice(0, 10).map(([username, g]) => ({ username, glow: g }));
    const mayPost = !pond.restricted || (!!me && !me.banned && (staff || me.approved));
    const asked = !mayPost && !!(await this.db.postRequest.findUnique({ where: { userId_pondId: { userId: r.userId, pondId: name } } }));
    const requests = staff ? (await this.db.postRequest.findMany({ where: { pondId: name }, orderBy: { createdAt: 'asc' }, take: 50, include: { user: { select: { username: true } } } })).map((x) => x.user.username) : [];
    return { private: pond.private, restricted: pond.restricted, mayPost, asked, requests, hideScoreHours: pond.hideScoreHours, minAge: pond.minAge, faq: pond.faq, calm: pond.calm, minGlow: pond.minGlow, eventTitle: pond.eventTitle, eventAt: pond.eventAt, top, staff, modNotes: staff ? pond.modNotes : '' };
  }

  @Post('ponds/:pond/hub') @UseGuards(Auth)
  async saveHub(@Req() r: any, @Param('pond') name: string, @Body() b: any) {
    await this.staff(r.userId, name);
    const data: { faq?: string; modNotes?: string; minGlow?: number; eventTitle?: string; eventAt?: Date | null; hideScoreHours?: number; minAge?: number; restricted?: boolean; private?: boolean; calm?: boolean } = {};
    if (typeof b.calm === 'boolean') data.calm = b.calm;
    if (typeof b.restricted === 'boolean') data.restricted = b.restricted;
    if (typeof b.private === 'boolean') {
      if ((await this.staff(r.userId, name)) !== 'OWNER') throw new ForbiddenException('Owner only');
      data.private = b.private;
    }
    if ([0, 1, 6, 24].includes(b.hideScoreHours)) data.hideScoreHours = b.hideScoreHours;
    if ([13, 16, 18].includes(b.minAge)) data.minAge = b.minAge;
    if (b.faq !== undefined) data.faq = str(b.faq, 2000, 0);
    if (b.modNotes !== undefined) data.modNotes = str(b.modNotes, 2000, 0);
    if (Number.isInteger(b.minGlow) && b.minGlow >= 0 && b.minGlow <= 100000) data.minGlow = b.minGlow;
    if (b.eventTitle !== undefined) {
      data.eventTitle = str(b.eventTitle, 100, 0);
      const at = new Date(b.eventAt ?? '');
      data.eventAt = data.eventTitle && !isNaN(at.getTime()) ? at : null;
    }
    await this.db.pond.update({ where: { name }, data });
    return { ok: true };
  }

  /** A member asks to post in a restricted pond. */
  @Post('ponds/:pond/request') @UseGuards(Auth)
  async ask(@Req() r: any, @Param('pond') pondId: string) {
    const me = await this.db.membership.findUnique({ where: { userId_pondId: { userId: r.userId, pondId } } });
    if (!me || me.banned) throw new ForbiddenException('Join the pond first');
    const key = { userId: r.userId, pondId };
    await this.db.postRequest.upsert({ where: { userId_pondId: key }, create: key, update: {} });
    return { ok: true };
  }

  @Post('ponds/:pond/requests') @UseGuards(Auth)
  async decide(@Req() r: any, @Param('pond') pondId: string, @Body() b: any) {
    await this.staff(r.userId, pondId);
    const userId = await this.user(b.username);
    const gone = await this.db.postRequest.deleteMany({ where: { userId, pondId } });
    if (!gone.count) throw new NotFoundException('No such request');
    if (b.approve === true) await this.db.membership.updateMany({ where: { userId, pondId, banned: false }, data: { approved: true } });
    return { ok: true };
  }

  @Post('me/pause-notices') @UseGuards(Auth)
  async pause(@Req() r: any, @Body() b: any) {
    if (![0, 1, 8, 24].includes(b.hours)) throw new ForbiddenException();
    await this.db.user.update({ where: { id: r.userId }, data: { quietUntil: b.hours ? new Date(Date.now() + b.hours * 3600000) : null } });
    return { ok: true };
  }

  @Post('ponds/:pond/rules') @UseGuards(Auth)
  async rules(@Req() r: any, @Param('pond') name: string, @Body() b: any) {
    await this.staff(r.userId, name);
    await this.db.pond.update({ where: { name }, data: { rules: str(b.rules, 2000, 0) } });
    return { ok: true };
  }

  /** Mods may ban members; only the owner may ban or appoint mods. */
  @Post('ponds/:pond/members') @UseGuards(Auth)
  async manage(@Req() r: any, @Param('pond') pondId: string, @Body() b: any) {
    const role = await this.staff(r.userId, pondId);
    const userId = await this.user(b.username);
    const key = { userId_pondId: { userId, pondId } };
    const target = await this.db.membership.findUnique({ where: key });
    if (target?.role === 'OWNER' || (target?.role === 'MODERATOR' && role !== 'OWNER')) throw new ForbiddenException();
    // Unban only lifts a real ban; it must not add someone to a pond without their invite.
    if (b.action === 'unban' && !target?.banned) throw new ForbiddenException('They are not banned');
    let data: { banned?: boolean; approved?: boolean; role?: 'MODERATOR' | 'MEMBER'; modSince?: Date | null };
    if (b.action === 'ban') data = { banned: true, approved: false, role: 'MEMBER', modSince: null };
    else if (b.action === 'unban') data = { banned: false };
    else if (b.action === 'mod' && role === 'OWNER' && target && !target.banned) data = { role: 'MODERATOR', modSince: target.role === 'MODERATOR' ? undefined : new Date() };
    else if (b.action === 'unmod' && role === 'OWNER' && target?.role === 'MODERATOR') data = { role: 'MEMBER', modSince: null };
    else throw new ForbiddenException();
    await this.db.membership.upsert({ where: key, create: { userId, pondId, ...data }, update: data });
    return { ok: true };
  }

  @Post('posts/:id/save') @UseGuards(Auth)
  async save(@Req() r: any, @Param('id') postId: string, @Body() b: any) {
    if (b.saved === true && !(await canRead(this.db, r.userId, postId))) throw new NotFoundException();
    const key = { userId: r.userId, postId };
    if (b.saved === true) {
      const p = await this.db.post.findUnique({ where: { id: postId } });
      if (!p || p.removed || p.archivedAt || p.createdAt > new Date()) throw new NotFoundException();
      await this.db.save.upsert({ where: { userId_postId: key }, create: key, update: {} });
    } else await this.db.save.deleteMany({ where: key });
    return { ok: true };
  }

  @Post('posts/:id/hide') @UseGuards(Auth)
  async hide(@Req() r: any, @Param('id') postId: string, @Body() b: any) {
    if (b.hidden !== false && !(await canRead(this.db, r.userId, postId))) throw new NotFoundException();
    const key = { userId: r.userId, postId };
    if (b.hidden === false) await this.db.hidden.deleteMany({ where: key });
    else {
      if (!(await this.db.post.findUnique({ where: { id: postId } }))) throw new NotFoundException();
      await this.db.hidden.upsert({ where: { userId_postId: key }, create: key, update: {} });
    }
    return { ok: true };
  }

  @Get('me/hidden') @UseGuards(Auth)
  async hidden(@Req() r: any) {
    const rows = await this.db.hidden.findMany({ where: { userId: r.userId }, include: { post: { include: { author: { select: { username: true } } } } } });
    // A removed post keeps its row but never shows its text again.
    const open = await this.db.post.findMany({ where: { id: { in: rows.map((x) => x.postId) }, AND: [await readable(this.db, r.userId)] }, select: { id: true } });
    const seen = new Set(open.map((p) => p.id));
    return rows.map(({ post: p }) => ({ id: p.id, pond: p.pondId, author: p.author.username, text: p.removed || !seen.has(p.id) ? '' : p.text }));
  }

  @Post('posts/:id/award') @UseGuards(Auth)
  async award(@Req() r: any, @Param('id') postId: string) {
    if (!(await canRead(this.db, r.userId, postId))) throw new NotFoundException();
    const p = await this.db.post.findUnique({ where: { id: postId } });
    if (!p || p.removed || p.archivedAt || p.createdAt > new Date()) throw new NotFoundException();
    if (p.authorId === r.userId) throw new ForbiddenException('You cannot award yourself');
    const [me, author] = await Promise.all([r.userId, p.authorId].map((id) => this.db.user.findUniqueOrThrow({ where: { id } })));
    if (await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: author.username }, { blockerId: author.id, blocked: me.username }] } }))
      throw new ForbiddenException('You cannot award this person');
    const key = { userId: r.userId, postId };
    if (!(await this.db.award.findUnique({ where: { userId_postId: key } }))) await notify(this.db, p.authorId, r.userId, 'award', postId);
    await this.db.award.upsert({ where: { userId_postId: key }, create: key, update: {} });
    return { ok: true };
  }
}
