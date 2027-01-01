import { HttpException } from '@nestjs/common';
import * as argon2 from 'argon2';
import { prove } from './providers';

type Owner = { password: string; googleId: string | null; appleId: string | null };

/**
 * Proves the person holds the account before a sensitive change: the password,
 * or a fresh sign-in with the Google/Apple account already linked to it.
 * Every failure becomes `fail`, so a provider error never signs the app out.
 */
export async function confirmOwner(u: Owner, b: any, fail: HttpException) {
  const provider = b?.provider;
  if (provider === 'google' || provider === 'apple') {
    const linked = provider === 'google' ? u.googleId : u.appleId;
    const sub = linked ? await prove(provider, b.idToken).then((p) => p.sub, () => null) : null;
    if (!linked || sub !== linked) throw fail;
    return;
  }
  if (typeof b?.password !== 'string' || !b.password || b.password.length > 200 || !(await argon2.verify(u.password, b.password))) throw fail;
}
