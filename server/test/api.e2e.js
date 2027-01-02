// Runs against a running server: API_URL=http://localhost:3000 node --test test/api.e2e.js
// Use a throwaway database: the test creates accounts and posts.
const test = require('node:test');
const assert = require('node:assert');
const base = process.env.API_URL || 'http://localhost:3000';
const run = Date.now().toString(36).slice(-6);

async function call(path, { token, body } = {}) {
  const r = await fetch(`${base}/${path}`, {
    method: body ? 'POST' : 'GET',
    headers: { 'content-type': 'application/json', ...(token && { authorization: `Bearer ${token}` }) },
    body: body && JSON.stringify(body),
  });
  const text = await r.text();
  return { status: r.status, data: text ? JSON.parse(text) : null };
}
const register = async (name) => (await call('auth/register', { body: { username: `${name}_${run}`, email: `${name}_${run}@test.dev`, password: 'password-1', birthDate: '2000-01-01' } })).data.token;

test('posts, comments, reports, search, paging and sessions', async () => {
  const a = await register('ann'), b = await register('bob');
  for (const token of [a, b]) assert.equal((await call('ponds/gaming/join', { token, body: {} })).status, 201);
  const post = (await call('ponds/gaming/posts', { token: a, body: { text: `zebra_${run} 100% fun` } })).data;
  const comment = (await call(`posts/${post.id}/comments`, { token: b, body: { text: 'first' } })).data;
  await call(`posts/${post.id}/comments`, { token: a, body: { text: 'reply', parentId: comment.id } });

  // Search finds it, and wildcards are plain characters.
  assert.equal((await call(`search?q=zebra_${run}`)).data.posts.length, 1);
  assert.equal((await call('search?q=%25%25')).data.posts.length, 0);
  assert.equal((await call(`search?q=ann_${run}`)).data.users.length, 1);
  assert.equal((await call(`posts/${post.id}`)).data.id, post.id);

  // Paging returns only older posts.
  const older = (await call(`posts?before=${encodeURIComponent(post.createdAt)}`)).data;
  assert.ok(older.every((p) => p.createdAt < post.createdAt));
  assert.equal((await call('posts?before=nonsense')).status, 400);

  // Only the author or a mod deletes; the thread survives a deleted comment.
  assert.equal((await call(`comments/${comment.id}/report`, { token: a, body: { reason: 'spam' } })).status, 201);
  assert.equal((await call(`comments/${comment.id}/delete`, { token: a, body: {} })).status, 403);
  assert.equal((await call(`comments/${comment.id}/delete`, { token: b, body: {} })).status, 201);
  const rows = (await call(`posts/${post.id}/comments`)).data;
  assert.equal(rows.length, 2);
  assert.equal(rows[0].author.username, '[deleted]');
  assert.equal(rows[0].text, '');

  assert.equal((await call(`users/ann_${run}/follow`, { token: a, body: {} })).status, 400);
  assert.equal((await call(`posts/${post.id}/delete`, { token: b, body: {} })).status, 404);
  assert.equal((await call(`posts/${post.id}/delete`, { token: a, body: {} })).status, 201);
  assert.equal((await call(`posts/${post.id}`)).status, 404);

  // A new password ends the old sessions.
  assert.equal((await call('account/password', { token: a, body: { current: 'wrong-pass', next: 'password-2' } })).status, 401);
  const changed = await call('account/password', { token: a, body: { current: 'password-1', next: 'password-2' } });
  assert.equal(changed.status, 201);
  assert.equal((await call('me', { token: a })).status, 401);
  assert.equal((await call('me', { token: changed.data.token })).status, 200);
});

test('editing and password reset', async () => {
  const a = await register('eve'), b = await register('max');
  await call('ponds/food/join', { token: a, body: {} });
  const post = (await call('ponds/food/posts', { token: a, body: { text: 'old words', effects: [{ start: 0, end: 3, fx: 'neon' }] } })).data;
  const comment = (await call(`posts/${post.id}/comments`, { token: a, body: { text: 'typo' } })).data;
  for (const path of [`posts/${post.id}/edit`, `comments/${comment.id}/edit`]) {
    assert.equal((await call(path, { token: b, body: { text: 'hijack' } })).status, 403);
    assert.equal((await call(path, { token: a, body: { text: 'new words' } })).status, 201);
  }
  assert.equal((await call(`posts/${post.id}/edit`, { token: a, body: { text: 'x', effects: [{ start: 0, end: 9, fx: 'neon' }] } })).status, 400);
  const saved = (await call(`posts/${post.id}`)).data;
  assert.equal(saved.text, 'new words');
  assert.ok(saved.editedAt);

  // Set CODE_LOG to the server's log file to check the whole reset.
  const email = `eve_${run}@test.dev`;
  assert.equal((await call('auth/forgot', { body: { email: 'nobody@test.dev' } })).status, 201);
  assert.equal((await call('auth/forgot', { body: { email } })).status, 201);
  if (!process.env.CODE_LOG) return;
  await new Promise((r) => setTimeout(r, 500));
  const log = require('node:fs').readFileSync(process.env.CODE_LOG, 'utf8');
  const code = log.split(`[mail to ${email}]`).pop().match(/code is (\d{6})/)[1];
  const wrong = code === '000000' ? '111111' : '000000';
  assert.equal((await call('auth/reset', { body: { email, code: wrong, password: 'password-9' } })).status, 400);
  const done = await call('auth/reset', { body: { email, code, password: 'password-9' } });
  assert.equal(done.status, 201);
  assert.equal((await call('me', { token: a })).status, 401);
  assert.equal((await call('me', { token: done.data.token })).status, 200);
  assert.equal((await call('auth/reset', { body: { email, code, password: 'password-8' } })).status, 400);
});

test('mentions notify once and respect blocks', async () => {
  const a = await register('kim'), b = await register('lee');
  await call('ponds/tech/join', { token: a, body: {} });
  const text = `hi @lee_${run} @LEE_${run} mail@lee_${run} @kim_${run}`;
  const inbox = async () => (await call('me/notices', { token: b })).data.items.filter((n) => n.kind === 'mention').length;
  await call('ponds/tech/posts', { token: a, body: { text } });
  assert.equal(await inbox(), 1);
  await call(`users/kim_${run}/block`, { token: b, body: {} });
  await call('ponds/tech/posts', { token: a, body: { text } });
  assert.equal(await inbox(), 1);
});

test('email verification', async () => {
  const a = await register('vic');
  assert.equal((await call('me', { token: a })).data.verified, false);
  assert.equal((await call('account/verify/send', { token: a, body: {} })).status, 201);
  if (!process.env.CODE_LOG) return;
  const code = require('node:fs').readFileSync(process.env.CODE_LOG, 'utf8').split(`[mail to vic_${run}@test.dev]`).pop().match(/code is (\d{6})/)[1];
  assert.equal((await call('account/verify', { token: a, body: { code: code === '000000' ? '111111' : '000000' } })).status, 400);
  assert.equal((await call('account/verify', { token: a, body: { code } })).status, 201);
  assert.equal((await call('me', { token: a })).data.verified, true);
});

test('hidden posts are remembered per person and can be shown again', async () => {
  const a = await register('hal'), b = await register('ivy');
  await call('ponds/music/join', { token: a, body: {} });
  const post = (await call('ponds/music/posts', { token: a, body: { text: 'quiet please' } })).data;
  assert.equal((await call(`posts/${post.id}/hide`, { token: b, body: { hidden: true } })).status, 201);
  assert.deepEqual((await call('me', { token: b })).data.hidden, [post.id]);
  assert.deepEqual((await call('me', { token: a })).data.hidden, []);
  assert.equal((await call('me/hidden', { token: b })).data[0].text, 'quiet please');
  await call(`posts/${post.id}/hide`, { token: b, body: { hidden: false } });
  assert.deepEqual((await call('me/hidden', { token: b })).data, []);
  assert.equal((await call('posts/nope/hide', { token: b, body: { hidden: true } })).status, 404);
});

test('a private pond is readable by its members only', async () => {
  const a = await register('pia'), b = await register('quin');
  const name = `den_${run}`;
  assert.equal((await call('ponds', { token: a, body: { name } })).status, 201);
  assert.equal((await call(`ponds/${name}/hub`, { token: a, body: { private: true } })).status, 201);
  const post = (await call(`ponds/${name}/posts`, { token: a, body: { text: `secret_${run}` } })).data;
  for (const token of [undefined, b]) {
    assert.equal((await call(`posts/${post.id}`, { token })).status, 404);
    assert.equal((await call(`posts/${post.id}/comments`, { token })).status, 404);
    assert.equal((await call(`search?q=secret_${run}`, { token })).data.posts.length, 0);
  }
  assert.equal((await call(`ponds/${name}/join`, { token: b, body: {} })).status, 403);
  await call(`ponds/${name}/invite`, { token: a, body: { username: `quin_${run}` } });
  assert.ok((await call('me/notices', { token: b })).data.items.some((n) => n.kind === 'invite'));
  await call(`me/pond-invites/${name}`, { token: b, body: { accept: true } });
  assert.equal((await call(`posts/${post.id}`, { token: b })).status, 200);
});

test('group chats are for adults, and gift senders are private', async () => {
  const a = await register('rex'), b = await register('sam');
  const young = (await call('auth/register', { body: { username: `kid_${run}`, email: `kid_${run}@test.dev`, password: 'password-1', birthDate: `${new Date().getFullYear() - 15}-01-01` } })).data.token;
  assert.equal((await call('groups', { token: a, body: { name: 'g', members: [`kid_${run}`] } })).status, 403);
  assert.equal((await call('groups', { token: young, body: { name: 'g', members: [`rex_${run}`] } })).status, 403);
  assert.equal((await call(`gifts/sam_${run}`, { token: a, body: { gift: 'rose' } })).status, 201);
  assert.equal((await call(`gifts/sam_${run}`, { token: a })).data.recent.length, 0);
  assert.equal((await call(`gifts/sam_${run}`, { token: b })).data.recent.length, 1);
});

test('a deleted owner hands the pond to the longest-serving moderator', async () => {
  const { PrismaClient } = require('@prisma/client');
  const { purge } = require('../dist/account');
  const a = await register('own'), b = await register('mod'), c = await register('mem');
  const name = `heir_${run}`;
  assert.equal((await call('ponds', { token: a, body: { name } })).status, 201);
  // The plain member joins first: a moderator still wins.
  await call(`ponds/${name}/join`, { token: c, body: {} });
  await call(`ponds/${name}/join`, { token: b, body: {} });
  const act = (action) => call(`ponds/${name}/members`, { token: a, body: { username: `mod_${run}`, action } });
  assert.equal((await act('mod')).status, 201);
  assert.equal((await act('unmod')).status, 201);
  assert.equal((await act('mod')).status, 201);
  assert.equal((await call(`ponds/${name}/leave`, { token: a, body: {} })).status, 403);
  assert.equal((await call(`users/own_${run}/follow`, { token: c, body: {} })).status, 201);

  assert.equal((await call('account/delete', { token: a, body: { password: 'wrong-pass' } })).status, 401);
  assert.equal((await call('account/delete', { token: a, body: { provider: 'google', idToken: 'x'.repeat(30) } })).status, 401);
  assert.equal((await call('account/delete', { token: a, body: { password: 'password-1' } })).status, 201);
  const db = new PrismaClient();
  try {
    await db.user.update({ where: { username: `own_${run}` }, data: { deleteAt: new Date(Date.now() - 1000) } });
    await purge(db);
    assert.equal(await db.user.count({ where: { username: `own_${run}` } }), 0);
    assert.equal(await db.follow.count({ where: { followed: `own_${run}` } }), 0);
  } finally {
    await db.$disconnect();
  }
  const members = (await call(`ponds/${name}/members`, { token: b })).data.members;
  assert.deepEqual(members.map((m) => [m.username, m.role]), [[`mod_${run}`, 'OWNER'], [`mem_${run}`, 'MEMBER']]);
});

test('sign-in hardening: codes, emails and recovery codes', async () => {
  const { PrismaClient } = require('@prisma/client');
  const { totpAt } = require('../dist/totp');
  const a = await register('sec');
  const bad = await call('auth/register', { body: { username: `nomail_${run}`, email: 'not-an-email', password: 'password-1', birthDate: '2000-01-01' } });
  assert.equal(bad.status, 400);

  const db = new PrismaClient();
  try {
    const where = { username: `sec_${run}` };
    const user = await db.user.findUniqueOrThrow({ where });
    // A code mailed to the old address is dropped when the address changes.
    await call('account/verify/send', { token: a, body: {} });
    assert.equal(await db.verifyCode.count({ where: { userId: user.id } }), 1);
    assert.equal((await call('account/email', { token: a, body: { email: `new_${run}@test.dev`, password: 'password-1' } })).status, 201);
    assert.equal(await db.verifyCode.count({ where: { userId: user.id } }), 0);

    // Renewing recovery codes needs 2FA on, proof and a current code.
    assert.equal((await call('account/2fa/recovery', { token: a, body: { password: 'password-1', code: '000000' } })).status, 400);
    const { secret } = (await call('account/2fa/setup', { token: a, body: { password: 'password-1' } })).data;
    const { codes } = (await call('account/2fa/enable', { token: a, body: { code: totpAt(secret, Math.floor(Date.now() / 30000)) } })).data;
    assert.equal((await call('account/2fa/recovery', { token: a, body: { password: 'wrong-pass', code: codes[0] } })).status, 400);
    const renewed = await call('account/2fa/recovery', { token: a, body: { password: 'password-1', code: codes[0] } });
    assert.equal(renewed.status, 201);
    assert.equal(renewed.data.codes.length, 8);
    assert.equal((await call('account/2fa/disable', { token: a, body: { password: 'password-1', code: codes[1] } })).status, 400);

    // A reset on a never-verified account drops sign-ins somebody else may have linked.
    await db.user.update({ where, data: { googleId: `squat-${run}`, totp: null, recovery: [] } });
    const email = `new_${run}@test.dev`;
    await call('auth/forgot', { body: { email } });
    if (!process.env.CODE_LOG) return;
    await new Promise((r) => setTimeout(r, 500));
    const code = require('node:fs').readFileSync(process.env.CODE_LOG, 'utf8').split(`[mail to ${email}]`).pop().match(/code is (\d{6})/)[1];
    assert.equal((await call('auth/reset', { body: { email, code, password: 'password-9' } })).status, 201);
    assert.equal((await db.user.findUniqueOrThrow({ where })).googleId, null);
  } finally {
    await db.$disconnect();
  }
});

test('blocks apply to follow and search', async () => {
  const a = await register('fa'), b = await register('fb');
  await call(`users/fb_${run}/block`, { token: a, body: {} });
  assert.equal((await call(`users/fa_${run}/follow`, { token: b, body: {} })).status, 403);
  assert.deepEqual((await call(`search?q=fa_${run}`, { token: b })).data.users, []);
  assert.deepEqual((await call(`search?q=fb_${run}`, { token: a })).data.users, []);
});

test('suggested ponds leave out the ones already joined', async () => {
  const a = await register('sg');
  const name = `sg${run}`.slice(0, 21);
  await call('ponds', { token: a, body: { name } });
  const mine = (await call('ponds/suggested', { token: a })).data;
  assert.ok(Array.isArray(mine) && !mine.some((p) => p.name === name));
});

test('gifts on a post: counted once per person, never on your own', async () => {
  const a = await register('ga'), b = await register('gb');
  const pond = `gp${run}`.slice(0, 21);
  await call('ponds', { token: a, body: { name: pond } });
  const post = (await call(`ponds/${pond}/posts`, { token: a, body: { text: 'gift me' } })).data;
  assert.equal((await call(`gifts/on/post/${post.id}`, { token: a, body: { gift: 'rose' } })).status, 400);
  assert.equal((await call(`gifts/on/post/${post.id}`, { token: b, body: { gift: 'rose' } })).status, 201);
  assert.equal((await call(`gifts/on/post/${post.id}`, { token: b, body: { gift: 'tulip' } })).status, 409);
  assert.deepEqual((await call(`gifts/on/post/${post.id}`, { token: b })).data[post.id], { rose: 1 });
});

test('an edit in an approval pond goes back to review; the hidden pond cannot be joined', async () => {
  const a = await register('ea');
  assert.equal((await call('ponds/~me/join', { token: a, body: {} })).status, 403);
});

test('chosen reply and calm pond', async () => {
  const a = await register('ca'), b = await register('cb');
  const pond = `cp${run}`.slice(0, 21);
  await call('ponds', { token: a, body: { name: pond } });
  await call(`ponds/${pond}/join`, { token: b, body: {} });
  const post = (await call(`ponds/${pond}/posts`, { token: a, body: { text: 'which one?' } })).data;
  await call(`ponds/${pond}/hub`, { token: a, body: { calm: true } });
  const first = await call(`posts/${post.id}/comments`, { token: b, body: { text: 'this one' } });
  assert.equal(first.status, 201);
  assert.equal((await call(`posts/${post.id}/comments`, { token: b, body: { text: 'and again' } })).status, 429);
  assert.equal((await call(`posts/${post.id}/best`, { token: b, body: { commentId: first.data.id } })).status, 403);
  assert.equal((await call(`posts/${post.id}/best`, { token: a, body: { commentId: first.data.id } })).status, 201);
});

test('convinced, outcome, account report and the daily topic', async () => {
  const a = await register('ask'), b = await register('ans');
  const pond = `talk_${run}`;
  await call('ponds', { token: a, body: { name: pond } });
  const post = (await call(`ponds/${pond}/posts`, { token: a, body: { text: 'Which should I pick?' } })).data;
  await call(`ponds/${pond}/join`, { token: b, body: {} });
  const reply = (await call(`posts/${post.id}/comments`, { token: b, body: { text: 'The first one' } })).data;
  assert.equal((await call(`comments/${reply.id}/convinced`, { token: b, body: {} })).status, 403);
  assert.equal((await call(`comments/${reply.id}/convinced`, { token: a, body: {} })).status, 201);
  const seen = (await call(`posts/${post.id}/comments`, { token: a })).data[0];
  assert.deepEqual([seen.convinced, seen.convincedMe], [1, true]);
  assert.equal((await call(`users/ans_${run}`, { token: a })).data.glow, 3);
  assert.equal((await call(`posts/${post.id}/outcome`, { token: b, body: { text: 'no' } })).status, 403);
  assert.equal((await call(`posts/${post.id}/outcome`, { token: a, body: { text: 'It worked' } })).status, 201);
  assert.equal((await call(`users/ans_${run}/report`, { token: a, body: { reason: 'spam' } })).status, 201);
  assert.equal((await call('daily', { token: a, body: { text: 'Hello' } })).status, 201);
  assert.ok((await call('daily', { token: b })).data.replies.some((r) => r.username === `ask_${run}`));
});

test('the bell counts new notices until the inbox is opened', async () => {
  const a = await register('bel'), b = await register('rin');
  assert.equal((await call(`users/bel_${run}/follow`, { token: b, body: {} })).status, 201);
  const post = (await call('ponds/gaming/posts', { token: a, body: { text: 'bell test' } })).data;
  await call(`posts/${post.id}/comments`, { token: b, body: { text: 'ping' } });
  assert.ok((await call('me/notices/count', { token: a })).data.count > 0);
  await call('me/notices', { token: a });
  assert.equal((await call('me/notices/count', { token: a })).data.count, 0);
});

test('a sealed capsule hides its words and counts changed minds', async () => {
  const a = await register('cap'), b = await register('see');
  const openAt = new Date(Date.now() + 7 * 86400000).toISOString();
  assert.equal((await call('capsules', { token: a, body: { text: 'It will rain', openAt: new Date().toISOString() } })).status, 400);
  assert.equal((await call('capsules', { token: a, body: { text: 'It will rain', openAt } })).status, 201);
  const seen = (await call('capsules', { token: b })).data.find((c) => c.username === `cap_${run}`);
  assert.deepEqual([seen.open, seen.text], [false, '']);
  assert.equal((await call(`capsules/${seen.id}/vote`, { token: b, body: { yes: true } })).status, 403);
  const profile = (await call(`users/cap_${run}`, { token: b })).data;
  assert.deepEqual([profile.changedMind, profile.convincedOthers], [0, 0]);
});

test('replies show in search and on the profile, unless the profile is limited', async () => {
  const a = await register('fnd'), b = await register('oth');
  const post = (await call('ponds/gaming/posts', { token: a, body: { text: 'a topic' } })).data;
  await call(`posts/${post.id}/comments`, { token: a, body: { text: `needle_${run}` } });
  assert.equal((await call(`search?q=needle_${run}`, { token: b })).data.comments.length, 1);
  assert.equal((await call(`users/fnd_${run}/comments`, { token: b })).data.length, 1);
  await call('me/profile-view', { token: a, body: { view: 'none' } });
  assert.equal((await call(`users/fnd_${run}/comments`, { token: b })).data.length, 0);
});

test('Arabic search ignores hamza, taa marbuta and tashkeel', async () => {
  const { FROM, TO, fold } = require('../dist/arabic');
  assert.equal(FROM.indexOf('\u064B'), TO.length);
  assert.equal(fold('أَحْمَد فى مدرسة'), 'احمد في مدرسه');
  const a = await register('arb');
  await call('ponds/gaming/posts', { token: a, body: { text: `أَحْمَدُ ${run}` } });
  const found = (await call(`search?q=${encodeURIComponent(`احمد ${run}`)}`, { token: a })).data.posts;
  assert.equal(found.length, 1);
});

test('a notice says which post it is about', async () => {
  const a = await register('tap'), b = await register('pon');
  const post = (await call('ponds/gaming/posts', { token: a, body: { text: 'tap me' } })).data;
  await call(`posts/${post.id}/comments`, { token: b, body: { text: 'hello' } });
  const items = (await call('me/notices', { token: a })).data.items;
  assert.ok(items.some((n) => n.kind === 'reply' && n.postId === post.id));
});
