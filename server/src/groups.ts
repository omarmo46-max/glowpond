import { BadRequestException, Body, Controller, ForbiddenException, Get, NotFoundException, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Auth, Db, oldEnough, str } from './core';

const LIMIT = 30;

@Controller('groups')
@UseGuards(Auth)
export class GroupApi {
  constructor(private db: Db) {}

  /** Adding someone follows the same rule as messaging them first, and never crosses a block. */
  private async addable(adderId: string, username: unknown) {
    const [me, u] = await Promise.all([
      this.db.user.findUniqueOrThrow({ where: { id: adderId } }),
      this.db.user.findUnique({ where: { username: str(username, 20).trim().toLowerCase() } }),
    ]);
    if (!u || u.deleteAt || u.pausedAt) throw new NotFoundException('No such user');
    const blocked = await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: u.username }, { blockerId: u.id, blocked: me.username }] } });
    const follows = u.dmPolicy === 'following' && !!(await this.db.follow.count({ where: { followerId: u.id, followed: me.username } }));
    // Private chats are for adults, the same rule as direct messages.
    if (!oldEnough(me.birthDate, 18) || !oldEnough(u.birthDate, 18)) throw new ForbiddenException('Group chats are not available');
    if (u.id !== me.id && (blocked || !(u.dmPolicy === 'all' || follows))) throw new ForbiddenException(`You cannot add ${u.username}`);
    return u.id;
  }

  @Get()
  async list(@Req() r: any) {
    const rows = await this.db.chatMember.findMany({
      where: { userId: r.userId }, include: { group: { include: { members: { include: { user: { select: { username: true } } } } } } },
    });
    return rows.map((x) => ({ id: x.groupId, name: x.group.name, members: x.group.members.map((m) => m.user.username) }));
  }

  @Post()
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async create(@Req() r: any, @Body() b: any) {
    const name = str(b.name, 40).trim();
    if (!name) throw new BadRequestException('Name the group');
    if (!Array.isArray(b.members) || !b.members.length || b.members.length >= LIMIT) throw new BadRequestException('Add 1 to 29 people');
    const ids = new Set<string>([r.userId]);
    for (const n of b.members) ids.add(await this.addable(r.userId, n));
    if (ids.size < 2) throw new BadRequestException('Add someone else');
    const g = await this.db.chatGroup.create({ data: { name, members: { create: [...ids].map((userId) => ({ userId })) } } });
    return { id: g.id };
  }

  /** Any member can rename the group, as any member can add people. */
  @Post(':id/rename')
  async rename(@Req() r: any, @Param('id') groupId: string, @Body() b: any) {
    await this.member(r.userId, groupId);
    const name = str(b.name, 40).trim();
    if (!name) throw new BadRequestException('Name the group');
    await this.db.chatGroup.update({ where: { id: groupId }, data: { name } });
    return { ok: true };
  }

  @Post(':id/add')
  async add(@Req() r: any, @Param('id') groupId: string, @Body() b: any) {
    if (!(await this.db.chatMember.findUnique({ where: { groupId_userId: { groupId, userId: r.userId } } }))) throw new NotFoundException();
    if ((await this.db.chatMember.count({ where: { groupId } })) >= LIMIT) throw new BadRequestException('The group is full');
    const userId = await this.addable(r.userId, b.username);
    await this.db.chatMember.upsert({ where: { groupId_userId: { groupId, userId } }, create: { groupId, userId }, update: {} });
    return { ok: true };
  }

  private async member(userId: string, groupId: string) {
    if (!(await this.db.chatMember.findUnique({ where: { groupId_userId: { groupId, userId } } }))) throw new NotFoundException();
  }

  @Get(':id/topics')
  async topics(@Req() r: any, @Param('id') groupId: string) {
    await this.member(r.userId, groupId);
    const rows = await this.db.chatTopic.findMany({ where: { groupId }, orderBy: { createdAt: 'desc' } });
    return rows.map((x) => ({ id: x.id, title: x.title }));
  }

  @Post(':id/topics')
  async topic(@Req() r: any, @Param('id') groupId: string, @Body() b: any) {
    await this.member(r.userId, groupId);
    const title = str(b.title, 60).trim();
    if (!title) throw new BadRequestException('Name the topic');
    if ((await this.db.chatTopic.count({ where: { groupId } })) >= 50) throw new BadRequestException('At most 50 topics');
    const x = await this.db.chatTopic.create({ data: { groupId, title } });
    return { id: x.id };
  }

  @Post(':id/leave')
  async leave(@Req() r: any, @Param('id') groupId: string) {
    await this.db.chatMember.deleteMany({ where: { groupId, userId: r.userId } });
    if (!(await this.db.chatMember.count({ where: { groupId } }))) {
      const topics = await this.db.chatTopic.findMany({ where: { groupId } });
      await this.db.message.deleteMany({ where: { room: { in: [`group:${groupId}`, ...topics.map((x) => `topic:${x.id}`)] } } });
      await this.db.chatGroup.deleteMany({ where: { id: groupId } });
    }
    return { ok: true };
  }
}
