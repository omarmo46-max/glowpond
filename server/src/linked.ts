import { BadRequestException, Body, ConflictException, Controller, ForbiddenException, Get, Param, Post, Req, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import * as argon2 from 'argon2';
import { Auth, Db, str } from './core';
import { prove, Provider } from './providers';

@Controller('links')
@UseGuards(Auth)
export class LinkedApi {
  constructor(private db: Db) {}

  @Get()
  async list(@Req() r: any) {
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    return { google: !!u.googleId, apple: !!u.appleId };
  }

  /** Adding or removing a way to sign in needs the password, so a borrowed phone cannot do it. */
  private async check(userId: string, provider: string, password: unknown): Promise<Provider> {
    if (provider !== 'google' && provider !== 'apple') throw new BadRequestException('Unknown provider');
    const u = await this.db.user.findUniqueOrThrow({ where: { id: userId } });
    if (!(await argon2.verify(u.password, str(password, 200)))) throw new ForbiddenException('Wrong password');
    return provider;
  }

  @Post(':provider')
  @Throttle({ default: { limit: 8, ttl: 60000 } })
  async link(@Req() r: any, @Param('provider') name: string, @Body() b: any) {
    const provider = await this.check(r.userId, name, b.password);
    const { sub } = await prove(provider, b.idToken);
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    try {
      await this.db.user.update({ where: { id: u.id }, data: {
        [`${provider}Id`]: sub, unlinked: u.unlinked.filter((p) => p !== provider) } });
    } catch (e: any) {
      if (e.code === 'P2002') throw new ConflictException('That account is linked to another user');
      throw e;
    }
    return this.list(r);
  }

  @Post(':provider/unlink')
  @Throttle({ default: { limit: 8, ttl: 60000 } })
  async unlink(@Req() r: any, @Param('provider') name: string, @Body() b: any) {
    const provider = await this.check(r.userId, name, b.password);
    const u = await this.db.user.findUniqueOrThrow({ where: { id: r.userId } });
    // Remembered, so a matching email cannot quietly sign in that way again.
    await this.db.user.update({ where: { id: u.id }, data: {
      [`${provider}Id`]: null, unlinked: [...new Set([...u.unlinked, provider])] } });
    return this.list(r);
  }
}
