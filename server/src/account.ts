import { BadRequestException, Body, Controller, Get, Post, Req, UnauthorizedException, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import * as argon2 from 'argon2';
import { randomInt } from 'crypto';
import { sendMail } from './mail';
import { Auth, Db, session, str } from './core';
import { confirmOwner } from './confirm';

export const GRACE_MS = 14 * 24 * 60 * 60 * 1000;

/**
 * Deletes accounts whose 14-day grace period has ended. A pond they own passes to
 * the longest-serving moderator, or to the oldest member when it has none.
 */
export async function purge(db: Db) {
  const due = await db.user.findMany({ where: { deleteAt: { lte: new Date() } }, select: { id: true } });
  for (const { id } of due) {
    await db.$transaction(async (tx) => {
      // Read again inside the transaction: signing in cancels the deletion.
      const u = await tx.user.findFirst({ where: { id, deleteAt: { lte: new Date() } }, include: { memberships: { where: { role: 'OWNER' } } } });
      if (!u) return;
      for (const { pondId } of u.memberships) {
        const where = { pondId, banned: false, userId: { not: u.id }, user: { deleteAt: null, pausedAt: null, suspendedAt: null } };
        const heir =
          (await tx.membership.findFirst({ where: { ...where, role: 'MODERATOR' }, orderBy: [{ modSince: { sort: 'asc', nulls: 'last' } }, { joinedAt: 'asc' }, { userId: 'asc' }] })) ??
          (await tx.membership.findFirst({ where, orderBy: [{ joinedAt: 'asc' }, { userId: 'asc' }] }));
        if (heir) await tx.membership.update({ where: { userId_pondId: { userId: heir.userId, pondId } }, data: { role: 'OWNER', approved: true } });
      }
      // Follows and blocks are stored by name: a later owner of the name must not inherit them.
      await tx.follow.deleteMany({ where: { OR: [{ followerId: u.id }, { followed: u.username }] } });
      await tx.block.deleteMany({ where: { OR: [{ blockerId: u.id }, { blocked: u.username }] } });
      await tx.user.delete({ where: { id: u.id } });
    });
  }
}

@Controller('account')
@UseGuards(Auth)
export class AccountApi {
  constructor(private db: Db) {}

  /** Needs the password. The new address starts unverified and old codes stop working. */
  @Post('email')
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  async email(@Req() r: any, @Body() b: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    const email = str(b.email, 200, 5).toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) throw new BadRequestException('Enter a valid email');
    // 400, not 401: the app signs the person out on 401.
    await confirmOwner(u, b, new BadRequestException('Could not confirm it is you'));
    if (email === u.email) return { ok: true };
    if (await this.db.user.findUnique({ where: { email } })) throw new BadRequestException('This email is already used');
    await this.db.user.update({ where: { id: u.id }, data: { email, verified: false } });
    await this.db.resetCode.deleteMany({ where: { userId: u.id } });
    // A code mailed to the old address must not verify the new one.
    await this.db.verifyCode.deleteMany({ where: { userId: u.id } });
    return { ok: true };
  }

  @Get('export')
  export(@Req() r: any) {
    return this.db.user.findUniqueOrThrow({
      where: { id: r.userId },
      select: { username: true, email: true, birthDate: true, memberships: true, posts: true, comments: true, votes: true, commentVotes: true, messages: true, giftsSent: true, giftsGot: true, contentGifts: true, convinced: true, dailyReplies: true, capsules: true, capsuleVotes: true, complaints: true, consents: true },
    });
  }

  @Post('verify/send')
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  async sendCode(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    if (u.verified) return { ok: true };
    const code = String(randomInt(1_000_000)).padStart(6, '0');
    const data = { hash: await argon2.hash(code), expiresAt: new Date(Date.now() + 15 * 60000), attempts: 0 };
    await this.db.verifyCode.upsert({ where: { userId: u.id }, create: { userId: u.id, ...data }, update: data });
    await sendMail(u.email, 'Glowpond email code', `Your code is ${code}. It works for 15 minutes.`);
    return { ok: true };
  }

  @Post('verify')
  async verify(@Req() r: any, @Body() b: any) {
    const code = str(b.code, 6, 6);
    const bad = () => new BadRequestException('Wrong or expired code');
    // Count the try before checking it: 5 tries per code.
    const open = await this.db.verifyCode.updateMany({ where: { userId: r.userId, attempts: { lt: 5 }, expiresAt: { gt: new Date() } }, data: { attempts: { increment: 1 } } });
    const row = open.count ? await this.db.verifyCode.findUnique({ where: { userId: r.userId } }) : null;
    if (!row || !(await argon2.verify(row.hash, code))) throw bad();
    await this.db.$transaction([
      this.db.user.update({ where: { id: r.userId }, data: { verified: true } }),
      this.db.verifyCode.deleteMany({ where: { userId: r.userId } }),
    ]);
    return { ok: true };
  }

  /** Ends every other session; this one gets a fresh token. */
  @Post('signout-others')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async signOutOthers(@Req() r: any) {
    const next = await this.db.user.update({ where: { id: r.userId }, data: { tokenVersion: { increment: 1 } } });
    return session(next.id, next.tokenVersion);
  }

  /** Once every 30 days. Follows and blocks are stored by name, so they move with it. */
  @Post('username')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async username(@Req() r: any, @Body() b: any) {
    const username = str(b.username, 20, 3).toLowerCase();
    if (!/^[a-z0-9_]+$/.test(username)) throw new BadRequestException('3-20 letters, numbers or _');
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    if (username === u.username) return { username };
    const next = u.renamedAt ? new Date(u.renamedAt.getTime() + 30 * 86400000) : null;
    if (next && next > new Date()) throw new BadRequestException(`You can change it again on ${next.toISOString().slice(0, 10)}`);
    try {
      await this.db.$transaction([
        this.db.user.update({ where: { id: u.id }, data: { username, renamedAt: new Date() } }),
        // Rows left behind by an earlier, deleted owner of the new name must not pass to this person.
        this.db.follow.deleteMany({ where: { followed: username } }),
        this.db.block.deleteMany({ where: { blocked: username } }),
        this.db.follow.updateMany({ where: { followed: u.username }, data: { followed: username } }),
        this.db.block.updateMany({ where: { blocked: u.username }, data: { blocked: username } }),
      ]);
    } catch (e: any) {
      if (e.code === 'P2002') throw new BadRequestException('This name is taken');
      throw e;
    }
    return { username };
  }

  /** Changing the password signs out every other device. */
  @Post('password')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async password(@Req() r: any, @Body() b: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    if (!(await argon2.verify(u.password, str(b.current, 128)))) throw new UnauthorizedException('Wrong password');
    const password = await argon2.hash(str(b.next, 128, 8));
    const next = await this.db.user.update({ where: { id: u.id }, data: { password, tokenVersion: { increment: 1 } } });
    await this.db.resetCode.deleteMany({ where: { userId: u.id } });
    return session(u.id, next.tokenVersion);
  }

  /** Hides the profile and posts and signs out everywhere. Signing in again undoes it. */
  @Post('pause')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async pause(@Req() r: any, @Body() b: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    await confirmOwner(u, b, new UnauthorizedException('Could not confirm it is you'));
    await this.db.user.update({ where: { id: u.id }, data: { pausedAt: new Date(), tokenVersion: { increment: 1 } } });
    return { ok: true };
  }

  @Post('delete')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  async remove(@Req() r: any, @Body() b: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    await confirmOwner(u, b, new UnauthorizedException('Could not confirm it is you'));
    await this.db.user.update({ where: { id: u.id }, data: { deleteAt: new Date(Date.now() + GRACE_MS) } });
    return { ok: true };
  }
}
