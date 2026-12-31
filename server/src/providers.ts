import { UnauthorizedException } from '@nestjs/common';
import { createPublicKey, verify } from 'crypto';
import { str } from './core';

export type Provider = 'google' | 'apple';
export type Proof = { sub: string; email: string };

const ids = (name: string) => (process.env[name] ?? '').split(',').filter(Boolean);

async function google(token: string): Promise<Proof> {
  const res = await fetch('https://oauth2.googleapis.com/tokeninfo?id_token=' + encodeURIComponent(token));
  const g: any = res.ok ? await res.json() : null;
  if (!g || !g.sub || !g.email || !ids('GOOGLE_CLIENT_IDS').includes(g.aud) || String(g.email_verified) !== 'true'
      || !['accounts.google.com', 'https://accounts.google.com'].includes(g.iss)) throw new UnauthorizedException();
  return { sub: String(g.sub), email: String(g.email).toLowerCase() };
}

/** Checks Apple's signature against Apple's public keys. */
async function apple(token: string): Promise<Proof> {
  const [head, claims, sig] = token.split('.');
  const read = (x: string) => { try { return JSON.parse(Buffer.from(x ?? '', 'base64url').toString()); } catch { return {}; } };
  const h = read(head), c = read(claims);
  const res = await fetch('https://appleid.apple.com/auth/keys');
  const jwk = res.ok ? ((await res.json()) as any).keys.find((k: any) => k.kid === h.kid) : null;
  if (!jwk || h.alg !== 'RS256' || !verify('RSA-SHA256', Buffer.from(`${head}.${claims}`),
        createPublicKey({ key: jwk, format: 'jwk' }), Buffer.from(sig ?? '', 'base64url'))
      || c.iss !== 'https://appleid.apple.com' || !ids('APPLE_CLIENT_IDS').includes(c.aud) || !(c.exp * 1000 > Date.now())
      || !c.sub || !c.email || String(c.email_verified) !== 'true') throw new UnauthorizedException();
  return { sub: String(c.sub), email: String(c.email).toLowerCase() };
}

export const prove = (provider: Provider, idToken: unknown) =>
  (provider === 'google' ? google : apple)(str(idToken, 4000, 20));
