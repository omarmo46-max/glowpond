import { Controller, Get } from '@nestjs/common';

/** Automated accounts, listed by username in BOT_USERNAMES (comma separated). */
@Controller('bots')
export class BotsApi {
  @Get()
  list() {
    return (process.env.BOT_USERNAMES ?? '').split(',').map((n) => n.trim()).filter(Boolean);
  }
}
