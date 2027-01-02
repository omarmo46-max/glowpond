import { BadRequestException, Body, Controller, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Auth, Db, str, viewer, convincedGlow, readable } from './core';

/** A block in either direction hides details; otherwise the owner's choice decides. */
export async function maySee(db: Db, viewerId: string, owner: { id: string; username: string; profileView: string }) {
  if (viewerId === owner.id) return true;
  const me = viewerId ? await db.user.findUnique({ where: { id: viewerId } }) : null;
  if (me && (await db.block.count({ where: { OR: [{ blockerId: me.id, blocked: owner.username }, { blockerId: owner.id, blocked: me.username }] } }))) return false;
  if (owner.profileView === 'all') return true;
  if (owner.profileView !== 'following' || !me) return false;
  return !!(await db.follow.count({ where: { followerId: owner.id, followed: me.username } }));
}

@Controller()
export class UsersApi {
  constructor(private db: Db) {}

  /** Public fields only: never email or birth date. */
  @Get('users/:name')
  async profile(@Req() r: any, @Param('name') name: string) {
    const u = await this.db.user.findUnique({ where: { username: name.toLowerCase() } });
    if (!u || u.deleteAt || u.pausedAt) throw new NotFoundException('No such user');
    const me = await viewer(this.db, r);
    if (!(await maySee(this.db, me, u)))
      return { username: u.username, avatar: u.avatar, photo: u.photo, banner: u.banner, joined: u.createdAt, limited: true,
        bio: '', status: '', badges: [], followers: null, following: null, awards: 0, glow: 0, changedMind: 0, convincedOthers: 0 };
    const [followers, following, glow, awards, commentGlow, extra, changedMind, convincedOthers] = await Promise.all([
      this.db.follow.count({ where: { followed: u.username } }),
      this.db.follow.count({ where: { followerId: u.id } }),
      this.db.vote.aggregate({ _sum: { value: true }, where: { post: { authorId: u.id, removed: null } } }),
      this.db.award.count({ where: { post: { authorId: u.id, removed: null } } }),
      this.db.commentVote.aggregate({ _sum: { value: true }, where: { comment: { authorId: u.id, post: { removed: null } } } }),
      convincedGlow(this.db, u.id),
      this.db.convinced.count({ where: { userId: u.id } }),
      this.db.convinced.count({ where: { comment: { authorId: u.id, deleted: false } } }),
    ]);
    return { username: u.username, avatar: u.avatar, photo: u.photo, bio: u.bio, banner: u.banner,
      profileView: me === u.id ? u.profileView : undefined, joined: u.createdAt, hideFollows: u.hideFollows, status: u.status,
      badges: [
        ...(Date.now() - u.createdAt.getTime() > 365 * 86400000 ? ['year'] : []),
        ...((glow._sum.value ?? 0) + (commentGlow._sum.value ?? 0) + extra >= 100 ? ['glow'] : []),
        ...(awards >= 5 ? ['awarded'] : []),
        ...(followers >= 10 && !u.hideFollows ? ['popular'] : []),
      ],
      followers: u.hideFollows ? null : followers, following: u.hideFollows ? null : following, awards, changedMind, convincedOthers, glow: (glow._sum.value ?? 0) + (commentGlow._sum.value ?? 0) + extra };
  }

  /** This person's latest replies, only where the viewer may see the profile and the post. */
  @Get('users/:name/comments')
  async comments(@Req() r: any, @Param('name') name: string) {
    const u = await this.db.user.findUnique({ where: { username: name.toLowerCase() } });
    if (!u || u.deleteAt || u.pausedAt) throw new NotFoundException('No such user');
    const me = await viewer(this.db, r);
    if (!(await maySee(this.db, me, u))) return [];
    const rows = await this.db.comment.findMany({
      where: { authorId: u.id, deleted: false, post: { AND: [await readable(this.db, me)], removed: null, archivedAt: null } },
      orderBy: { createdAt: 'desc' }, take: 50, select: { id: true, text: true, postId: true, createdAt: true, post: { select: { pondId: true } } },
    });
    return rows.map(({ post, ...c }) => ({ ...c, pond: post.pondId }));
  }

  @Post('me/profile-view') @UseGuards(Auth)
  async profileView(@Req() r: any, @Body() b: any) {
    if (!['all', 'following', 'none'].includes(b.view)) throw new BadRequestException();
    await this.db.user.update({ where: { id: r.userId }, data: { profileView: b.view } });
    return { ok: true };
  }

  @Post('users/:name/block') @UseGuards(Auth)
  async block(@Req() r: any, @Param('name') name: string, @Body() b: any) {
    const key = { blockerId: r.userId, blocked: name.toLowerCase() };
    if (b.blocked === false) await this.db.block.deleteMany({ where: key });
    else {
      if (!(await this.db.user.findUnique({ where: { username: key.blocked } }))) throw new NotFoundException('No such user');
      const me = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
      if (me.username === key.blocked) throw new BadRequestException('You cannot block yourself');
      await this.db.block.upsert({ where: { blockerId_blocked: key }, create: key, update: {} });
      // A block ends following in both directions.
      await this.db.follow.deleteMany({ where: { OR: [{ followerId: me.id, followed: key.blocked }, { followerId: (await this.db.user.findUniqueOrThrow({ where: { username: key.blocked } })).id, followed: me.username }] } });
    }
    return { ok: true };
  }

  /** Notices for a followed person's new posts. */
  @Post('users/:name/bell') @UseGuards(Auth)
  async bell(@Req() r: any, @Param('name') name: string, @Body() b: any) {
    const done = await this.db.follow.updateMany({ where: { followerId: r.userId, followed: name.toLowerCase() }, data: { bell: b.on === true } });
    if (!done.count) throw new BadRequestException('Follow them first');
    return { ok: true };
  }

  @Get('me/social') @UseGuards(Auth)
  async social(@Req() r: any) {
    const me = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    const bells = await this.db.follow.findMany({ where: { followerId: r.userId, bell: true } });
    return { dmPolicy: me.dmPolicy, bells: bells.map((x) => x.followed) };
  }

  @Post('me/dm-policy') @UseGuards(Auth)
  async dmPolicy(@Req() r: any, @Body() b: any) {
    if (!['all', 'following', 'none'].includes(b.policy)) throw new BadRequestException();
    await this.db.user.update({ where: { id: r.userId }, data: { dmPolicy: b.policy } });
    return { ok: true };
  }

  @Post('me/hide-follows') @UseGuards(Auth)
  async hideFollows(@Req() r: any, @Body() b: any) {
    await this.db.user.update({ where: { id: r.userId }, data: { hideFollows: b.hidden === true } });
    return { ok: true };
  }

  @Post('me/status') @UseGuards(Auth)
  async status(@Req() r: any, @Body() b: any) {
    await this.db.user.update({ where: { id: r.userId }, data: { status: str(b.status, 60, 0).trim() } });
    return { ok: true };
  }

  @Post('me/profile') @UseGuards(Auth)
  async edit(@Req() r: any, @Body() b: any) {
    if (!Number.isInteger(b.banner) || b.banner < 0 || b.banner > 3) throw new BadRequestException('Bad banner');
    await this.db.user.update({ where: { id: r.userId }, data: { bio: str(b.bio, 160, 0).trim(), banner: b.banner } });
    return { ok: true };
  }
}
