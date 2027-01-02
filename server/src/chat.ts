import { flood } from './safety';
import { Throttle } from '@nestjs/throttler';
import { Body, Controller, ForbiddenException, Get, Injectable, NotFoundException, Param, Post, Query, Req, UseGuards } from '@nestjs/common';
import { WebSocket, WebSocketServer } from 'ws';
import { Auth, Db, str, userOf, vanishAt, PROFILE, oldEnough, automod } from './core';
import { spendInText } from './shop';

export const typingRoom = (data: string) => /^typing\|((?:pond|dm|group|topic):[a-z0-9_]{1,40})$/.exec(data)?.[1] ?? null;

/** Pushes "this room changed" to the sockets of allowed users only. */
@Injectable()
export class Live {
  private users = new Map<string, Set<WebSocket>>();
  constructor(private db: Db) {}

  /** Tells the other side someone is typing, only where they could send. */
  private async typing(userId: string, room: string) {
    const [kind, id = ''] = room.split(':');
    const me = await this.db.user.findUnique({ where: { id: userId } });
    if (!me) return;
    let ids: string[] = [];
    if (kind === 'pond') {
      ids = (await this.db.membership.findMany({ where: { pondId: id, banned: false } })).map((m) => m.userId);
    } else if (kind === 'dm') {
      const t = await this.db.dmThread.findUnique({ where: { id }, include: { from: true, to: true } });
      if (!t || !t.accepted || t.blocked) return;
      const blocks = await this.db.block.count({ where: { OR: [
        { blockerId: t.fromId, blocked: t.to.username }, { blockerId: t.toId, blocked: t.from.username }] } });
      if (!blocks) ids = [t.fromId, t.toId];
    } else if (kind === 'group' || kind === 'topic') {
      const groupId = kind === 'group' ? id : (await this.db.chatTopic.findUnique({ where: { id } }))?.groupId ?? '';
      ids = (await this.db.chatMember.findMany({ where: { groupId } })).map((m) => m.userId);
    }
    if (!ids.includes(userId)) return;
    this.push(ids.filter((x) => x !== userId), `typing|${room}|${me.username}`);
  }
  attach(server: any) {
    new WebSocketServer({ server, path: '/live', maxPayload: 1024 }).on('connection', async (ws, req) => {
      ws.on('error', () => ws.close());
      try {
        const token = String(req.headers.authorization).replace('Bearer ', '');
        const id = await userOf(this.db, token);
        if (ws.readyState !== ws.OPEN) return;
        // An ended session, suspension or password change must also end the live connection.
        const check = setInterval(() => userOf(this.db, token).catch(() => ws.close()), 60000);
        ws.on('close', () => clearInterval(check));
        const set = this.users.get(id) ?? new Set<WebSocket>();
        this.users.set(id, set.add(ws));
        ws.on('close', () => {
          set.delete(ws);
          if (!set.size && this.users.get(id) === set) this.users.delete(id);
        });
        let last = 0;
        ws.on('message', (data) => {
          const room = typingRoom(String(data));
          if (!room || Date.now() - last < 1500) return;
          last = Date.now();
          this.typing(id, room).catch(console.error);
        });
      } catch {
        ws.close();
      }
    });
  }
  push(ids: string[], room: string) {
    for (const id of ids) this.users.get(id)?.forEach((ws) => ws.send(room));
  }
}

@Controller()
@UseGuards(Auth)
export class ChatApi {
  constructor(private db: Db, private live: Live) {}

  /** Returns who may see the room, or throws. */
  private async access(userId: string, room: string) {
    if (room === `pond:${PROFILE}`) throw new ForbiddenException('Not a community');
    const [kind, id] = room.split(':');
    if (kind === 'pond') {
      const members = await this.db.membership.findMany({ where: { pondId: id ?? '', banned: false } });
      if (!members.some((m) => m.userId === userId)) throw new ForbiddenException('Join the pond first');
      return { ids: members.map((m) => m.userId), thread: null };
    }
    if (kind === 'group' || kind === 'topic') {
      const groupId = kind === 'group' ? id ?? '' : (await this.db.chatTopic.findUnique({ where: { id: id ?? '' } }))?.groupId ?? '';
      const ids = (await this.db.chatMember.findMany({ where: { groupId } })).map((m) => m.userId);
      if (!ids.includes(userId)) throw new ForbiddenException('You are not in this group');
      const me = await this.db.user.findUniqueOrThrow({ where: { id: userId } });
      if (!oldEnough(me.birthDate, 18)) throw new ForbiddenException('Group chats are not available');
      return { ids, thread: null };
    }
    const thread = await this.db.dmThread.findUnique({ where: { id: id ?? '' } });
    if (kind !== 'dm' || !thread || thread.blocked || ![thread.fromId, thread.toId].includes(userId))
      throw new ForbiddenException();
    return { ids: [thread.fromId, thread.toId], thread };
  }

  /** The pond's AutoMod list applies to its chat, not only to posts and comments. */
  private async moderated(room: string, text: string) {
    const [kind, id = ''] = room.split(':');
    if (kind === 'pond') automod((await this.db.pond.findUnique({ where: { name: id } }))?.blockedWords ?? [], text);
    return text;
  }

  @Get('chat/:room')
  async history(@Req() r: any, @Param('room') room: string, @Query('take') take?: string) {
    const { ids, thread } = await this.access(r.userId, room);
    const now = new Date();
    await this.db.user.update({ where: { id: r.userId }, data: { lastSeenAt: now } });
    if (thread?.accepted) {
      const mine = thread.fromId === r.userId;
      const before = mine ? thread.fromReadAt : thread.toReadAt;
      const fresh = await this.db.message.count({ where: { room, authorId: { not: r.userId }, createdAt: before ? { gt: before } : undefined } });
      await this.db.dmThread.update({ where: { id: thread.id }, data: mine ? { fromReadAt: now } : { toReadAt: now } });
      // Only new reading is announced, so two open rooms do not reload each other forever.
      if (fresh) this.live.push(ids.filter((x) => x !== r.userId), room);
    }
    const rows = await this.db.message.findMany({
      where: { room, OR: [{ expiresAt: null }, { expiresAt: { gt: now } }] }, orderBy: { createdAt: 'desc' }, take: Math.min(Math.max(Number(take) || 100, 1), 1000),
      include: { author: { select: { username: true } }, reactions: true },
    });
    return rows.map((m) => ({ id: m.id, author: m.author.username, text: m.text, quote: m.quote, at: m.createdAt, edited: m.editedAt != null,
      reactions: m.reactions.map((x) => x.emoji) }));
  }

  @Throttle({ default: { limit: 40, ttl: 60000 } })
  @Post('chat/:room')
  async send(@Req() r: any, @Param('room') room: string, @Body() b: any) {
    flood(r.userId, `chat:${room}`, b.text, 3);
    const { ids, thread } = await this.access(r.userId, room);
    if (thread && !thread.accepted) {
      if (thread.fromId !== r.userId) throw new ForbiddenException('Accept the request first');
      if (await this.db.message.count({ where: { room } })) throw new ForbiddenException('Waiting for them to accept');
    }
    if (thread) {
      const people = await this.db.user.findMany({ where: { id: { in: ids } } });
      const blocks = await this.db.block.count({ where: { OR: people.map((p) => ({ blockerId: { in: ids }, blocked: p.username })) } });
      if (blocks) throw new ForbiddenException('Messages are blocked');
    }
    // The quote is built here from a message of the same room, so it cannot be faked.
    const to = b.replyTo ? await this.db.message.findFirst({
      where: { id: str(b.replyTo, 60), room }, include: { author: { select: { username: true } } } }) : null;
    const quote = to ? `${to.author.username}: ${to.text}`.slice(0, 120) : '';
    const text = await this.moderated(room, str(b.text, 2000));
    await spendInText(this.db, r.userId, text);
    await this.db.message.create({ data: { room, authorId: r.userId, text, quote, expiresAt: vanishAt(thread?.vanishHours ?? 0) } });
    await this.db.user.update({ where: { id: r.userId }, data: { lastSeenAt: new Date() } });
    this.live.push(ids, room);
    return { ok: true };
  }

  /** One reaction per person; sending the same one again takes it back. */
  @Post('messages/:id/react')
  async react(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const m = await this.db.message.findUnique({ where: { id } });
    if (!m) throw new NotFoundException();
    const { ids, thread } = await this.access(r.userId, m.room);
    if (thread) {
      const people = await this.db.user.findMany({ where: { id: { in: ids } } });
      if (await this.db.block.count({ where: { OR: people.map((p) => ({ blockerId: { in: ids }, blocked: p.username })) } }))
        throw new ForbiddenException('Messages are blocked');
    }
    const emoji = str(b.emoji, 8);
    if (!['❤️', '😂', '👍', '🔥', '😮', '😢'].includes(emoji)) throw new ForbiddenException('Unknown reaction');
    const key = { messageId: id, userId: r.userId };
    const old = await this.db.messageReaction.findUnique({ where: { messageId_userId: key } });
    if (old?.emoji === emoji) await this.db.messageReaction.delete({ where: { messageId_userId: key } });
    else await this.db.messageReaction.upsert({ where: { messageId_userId: key }, create: { ...key, emoji }, update: { emoji } });
    this.live.push(ids, m.room);
    return { ok: true };
  }

  @Post('messages/:id/edit')
  async edit(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const m = await this.db.message.findUnique({ where: { id } });
    if (!m || m.authorId !== r.userId) throw new NotFoundException();
    const { ids, thread } = await this.access(r.userId, m.room);
    if (thread) {
      const people = await this.db.user.findMany({ where: { id: { in: ids } } });
      const blocks = await this.db.block.count({ where: { OR: people.map((p) => ({ blockerId: { in: ids }, blocked: p.username })) } });
      if (blocks) throw new ForbiddenException('Messages are blocked');
    }
    // A reported message keeps the text that was reported.
    if (await this.db.messageReport.count({ where: { messageId: id } })) throw new ForbiddenException('This message is under review');
    const text = await this.moderated(m.room, str(b.text, 2000));
    await spendInText(this.db, r.userId, text, m.text);
    await this.db.message.update({ where: { id }, data: { text, editedAt: new Date() } });
    this.live.push(ids, m.room);
    return { ok: true };
  }

  @Post('messages/:id/delete')
  async remove(@Req() r: any, @Param('id') id: string) {
    const m = await this.db.message.findUnique({ where: { id } });
    if (!m || m.authorId !== r.userId) throw new NotFoundException();
    const { ids } = await this.access(r.userId, m.room);
    // A reported message stays so moderators can still review it.
    if (await this.db.messageReport.count({ where: { messageId: id } })) throw new ForbiddenException('This message is under review');
    await this.db.message.delete({ where: { id } });
    this.live.push(ids, m.room);
    return { ok: true };
  }

  @Post('messages/:id/report')
  async report(@Req() r: any, @Param('id') id: string) {
    const m = await this.db.message.findUnique({ where: { id } });
    if (!m) throw new NotFoundException();
    await this.access(r.userId, m.room);
    const key = { messageId: id, reporterId: r.userId };
    await this.db.messageReport.upsert({ where: { messageId_reporterId: key }, create: { ...key, reason: 'abuse' }, update: {} });
    return { ok: true };
  }

  @Get('dms')
  async list(@Req() r: any) {
    const rows = await this.db.dmThread.findMany({
      where: { blocked: false, OR: [{ fromId: r.userId }, { toId: r.userId }] },
      include: { from: { select: { username: true } }, to: { select: { username: true } } },
    });
    const now = new Date();
    return Promise.all(rows.map(async (t) => {
      const incoming = t.toId === r.userId;
      // Messages from the other person since this side last opened the chat.
      const read = incoming ? t.toReadAt : t.fromReadAt;
      const unread = await this.db.message.count({ where: { room: `dm:${t.id}`, authorId: { not: r.userId }, createdAt: read ? { gt: read } : undefined,
        OR: [{ expiresAt: null }, { expiresAt: { gt: now } }] } });
      // A request is not opened as read, so it keeps its own label instead of a count.
      return { id: t.id, accepted: t.accepted, incoming, unread: t.accepted ? unread : 0, other: incoming ? t.from.username : t.to.username };
    }));
  }

  /** What the other person allows us to see. Hiding your own also hides theirs from you. */
  @Get('dms/:id/state')
  async state(@Req() r: any, @Param('id') id: string) {
    const { thread } = await this.access(r.userId, `dm:${id}`);
    const mine = thread!.fromId === r.userId;
    const [me, other] = await Promise.all([r.userId, mine ? thread!.toId : thread!.fromId]
      .map((x) => this.db.user.findUniqueOrThrow({ where: { id: x } })));
    // A block from a profile hides presence too, not only new messages.
    const blocks = await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: other.username }, { blockerId: other.id, blocked: me.username }] } });
    const open = thread!.accepted && !blocks;
    return { vanishHours: thread!.vanishHours,
      seen: open && !me.hideSeen && !other.hideSeen ? other.lastSeenAt : null,
      read: open && !me.hideRead && !other.hideRead ? (mine ? thread!.toReadAt : thread!.fromReadAt) : null };
  }

  /** Either side of an accepted chat sets it; it applies to messages sent from now on. */
  @Post('dms/:id/vanish')
  async vanish(@Req() r: any, @Param('id') id: string, @Body() b: any) {
    const { ids, thread } = await this.access(r.userId, `dm:${id}`);
    if (!thread!.accepted || ![0, 1, 24, 168].includes(b.hours)) throw new ForbiddenException();
    await this.db.dmThread.update({ where: { id }, data: { vanishHours: b.hours } });
    this.live.push(ids, `dm:${id}`);
    return { ok: true };
  }

  @Get('chat-privacy')
  async privacy(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    return { hideSeen: u.hideSeen, hideRead: u.hideRead };
  }

  @Post('chat-privacy')
  async setPrivacy(@Req() r: any, @Body() b: any) {
    await this.db.user.update({ where: { id: r.userId }, data: { hideSeen: b.hideSeen === true, hideRead: b.hideRead === true } });
    return { ok: true };
  }

  @Post('dms/:username')
  async open(@Req() r: any, @Param('username') username: string) {
    const other = await this.db.user.findUnique({ where: { username: username.toLowerCase() } });
    if (!other || other.id === r.userId) throw new NotFoundException('No such user');
    const old = await this.db.dmThread.findFirst({ where: { OR: [
      { fromId: r.userId, toId: other.id }, { fromId: other.id, toId: r.userId }] } });
    if (old) return { id: old.id };
    const adult = new Date();
    adult.setFullYear(adult.getFullYear() - 18);
    const me = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    if (other.deleteAt || other.pausedAt) throw new NotFoundException('No such user');
    if (await this.db.block.count({ where: { OR: [{ blockerId: me.id, blocked: other.username }, { blockerId: other.id, blocked: me.username }] } }))
      throw new ForbiddenException('This person does not accept new messages from you');
    if (other.birthDate > adult || me.birthDate > adult) throw new ForbiddenException('Direct messages are not available');
    if (other.dmPolicy === 'none' || (other.dmPolicy === 'following' && !(await this.db.follow.count({ where: { followerId: other.id, followed: me.username } }))))
      throw new ForbiddenException('This person does not accept new messages from you');
    const t = await this.db.dmThread.create({ data: { fromId: r.userId, toId: other.id } });
    return { id: t.id };
  }

  @Post('dms/:id/:action')
  async answer(@Req() r: any, @Param('id') id: string, @Param('action') action: string) {
    const t = await this.db.dmThread.findUnique({ where: { id } });
    if (!t || ![t.fromId, t.toId].includes(r.userId)) throw new NotFoundException();
    if (action === 'block') await this.db.dmThread.update({ where: { id }, data: { blocked: true } });
    else if (action === 'accept' && t.toId === r.userId) await this.db.dmThread.update({ where: { id }, data: { accepted: true } });
    else throw new ForbiddenException();
    return { ok: true };
  }
}
