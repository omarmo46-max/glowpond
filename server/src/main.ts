import { LinkedApi } from './linked';
import 'reflect-metadata';
import { ShopApi } from './shop';
import { Module } from '@nestjs/common';
import { APP_GUARD, NestFactory } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { ThrottlerStorageRedisService } from '@nest-lab/throttler-storage-redis';
import { PondApi } from './ponds';
import { UsersApi } from './users';
import { MeApi } from './me';
import { TotpApi } from './totp';
import { AccountApi, purge } from './account';
import { AuthApi, ContentApi } from './api';
import { announceDue, Auth, Db, purgeMessages, secret } from './core';
import { ChatApi, Live } from './chat';
import { ModApi } from './mod';
import { MediaApi } from './media';
import { SearchApi } from './search';
import { BotsApi } from './bots';
import { ConsentApi, retention } from './safety';
import { Admin, AdminApi, ErrorApi, PublicAdminApi, seedOwner } from './admin';
import { CoauthorApi } from './coauthor';
import { GiftApi } from './gifts';
import { DailyApi } from './daily';
import { CapsuleApi } from './capsules';
import { DevicesApi } from './devices';
import { GroupApi } from './groups';
import { ContestApi } from './contests';

@Module({
  imports: [ThrottlerModule.forRoot({
    throttlers: [{ ttl: 60000, limit: 120 }],
    // The end-to-end tests make hundreds of calls from one address.
    skipIf: () => process.env.NODE_ENV === 'test',
    // With REDIS_URL the rate limits are shared between servers and survive restarts.
    storage: process.env.REDIS_URL ? new ThrottlerStorageRedisService(process.env.REDIS_URL) : undefined,
  })],
  controllers: [AuthApi, ContentApi, ChatApi, MediaApi, AdminApi, AccountApi, PondApi, MeApi, UsersApi, ModApi, SearchApi, TotpApi, BotsApi, LinkedApi, CoauthorApi, DevicesApi, GiftApi, GroupApi, ContestApi, DailyApi, CapsuleApi, ErrorApi, PublicAdminApi, ConsentApi, ShopApi],
  providers: [Db, Auth, Live, Admin, { provide: APP_GUARD, useClass: ThrottlerGuard }],
})
class App {}

async function start() {
  secret();
  const app = await NestFactory.create(App);
  // Behind a hosting proxy, rate limits must count each visitor, not the proxy.
  if (process.env.TRUST_PROXY) app.getHttpAdapter().getInstance().set('trust proxy', Number(process.env.TRUST_PROXY));
  // Only the web admin page needs cross-origin access; the mobile app does not.
  if (process.env.CORS_ORIGIN) app.enableCors({ origin: process.env.CORS_ORIGIN.split(',') });
  const db = app.get(Db);
  for (const name of ['gaming', 'food', 'cats', 'anime', 'music', 'tech'])
    await db.pond.upsert({ where: { name }, create: { name }, update: {} });
  await seedOwner(db);
  await purge(db);
  await retention(db);
  setInterval(() => retention(db).catch(console.error), 6 * 60 * 60 * 1000);
  await purgeMessages(db);
  setInterval(() => purgeMessages(db).catch(console.error), 10 * 60 * 1000);
  setInterval(() => purge(db).catch(console.error), 60 * 60 * 1000);
  setInterval(() => announceDue(db).catch(console.error), 60 * 1000);
  app.get(Live).attach(app.getHttpServer());
  await app.listen(process.env.PORT || 3000);
}
start();
