const test = require('node:test');
const assert = require('node:assert');
const { effects, str, sticker, poll, link, flair, publishAt, avatar, words, automod, style } = require('../dist/core');

test('effects are validated', () => {
  assert.deepEqual(effects([{ start: 0, end: 3, fx: 'neon', extra: 1 }], 5), [{ start: 0, end: 3, fx: 'neon' }]);
  assert.throws(() => effects([{ start: 0, end: 9, fx: 'neon' }], 5));
  assert.throws(() => effects([{ start: 0, end: 3, fx: '<script>' }], 5));
  assert.throws(() => effects([{ start: 0, end: 3, fx: 'neon' }, { start: 2, end: 4, fx: 'ice' }], 5));
});

test('input limits', () => {
  assert.throws(() => str('ab', 20, 3));
  assert.equal(sticker('no-such-sticker'), null);
});

test('polls and links are validated', () => {
  assert.deepEqual(poll(undefined), []);
  assert.throws(() => poll(['one']));
  assert.equal(link('https://example.com/a'), 'https://example.com/a');
  assert.throws(() => link('javascript:alert(1)'));
  assert.throws(() => link('https://u:p@example.com'));
});

test('flair and schedule are validated', () => {
  assert.equal(flair('hack'), null);
  assert.ok(publishAt(1) > new Date());
  assert.throws(() => publishAt(-1));
  assert.throws(() => publishAt(721));
});

test('avatar choices are bounded', () => {
  const ok = [5, 7, 7, 5, 5, 4, 7, 7, 6, 5, 7];
  assert.deepEqual(avatar(ok), ok);
  assert.throws(() => avatar([6, ...ok.slice(1)]));
  assert.throws(() => avatar([0, 1]));
});

test('comments allow at most 2 effects', () => {
  const fx = (start) => ({ start, end: start + 1, fx: 'neon' });
  assert.equal(effects([fx(0), fx(2)], 9, 2).length, 2);
  assert.throws(() => effects([fx(0), fx(2), fx(4)], 9, 2));
});

test('automod matches whole words in English and Arabic', () => {
  const list = words([' Spam ', 'ممنوع', '']);
  assert.throws(() => automod(list, 'SPAM!'));
  assert.throws(() => automod(list, 'هذا مَمنوع هنا'));
  assert.doesNotThrow(() => automod(list, 'spammer is fine'));
});

test('name effects and frames unlock with glow', () => {
  assert.deepEqual(style('neon', 0, 0), { nameFx: 'neon', frame: 0 });
  assert.throws(() => style('fire', 0, 10));
  assert.throws(() => style('toString', 0, 9999));
  assert.throws(() => style(null, 4, 200));
  assert.throws(() => style(null, 9, 9999));
});

test('only well-formed typing signals are accepted', () => {
  const { typingRoom } = require('../dist/chat');
  assert.equal(typingRoom('typing|pond:gaming'), 'pond:gaming');
  assert.equal(typingRoom('typing|admin:x'), null);
  assert.equal(typingRoom('typing|pond:a|b'), null);
});

test('poll length, descriptions and search dates are validated', () => {
  const { pollEnd, altTexts, dateRange } = require('../dist/core');
  const start = new Date('2026-01-01T00:00:00Z');
  assert.equal(pollEnd(0, start), null);
  assert.equal(pollEnd(3, start).toISOString(), '2026-01-04T00:00:00.000Z');
  assert.throws(() => pollEnd(2, start));
  assert.deepEqual(altTexts([' a cat ']), ['a cat']);
  assert.throws(() => altTexts(['x'.repeat(201)]));
  assert.throws(() => dateRange('nope'));
  assert.throws(() => dateRange('2026-02-02', '2026-01-01'));
  assert.ok(dateRange(undefined, '2999-01-01').lte <= new Date());
});

test('quiet hours, hidden scores, age, choices and keywords', () => {
  const c = require('../dist/core');
  const at = (t) => new Date(`2026-01-01T${t}:00Z`);
  assert.equal(c.inQuietHours(1320, 480, at('23:00')), true);
  assert.equal(c.inQuietHours(1320, 480, at('12:00')), false);
  assert.equal(c.inQuietHours(null, null, at('12:00')), false);
  assert.equal(c.scoreHidden(at('11:30'), 1, at('12:00')), true);
  assert.equal(c.scoreHidden(at('11:30'), 0, at('12:00')), false);
  assert.equal(c.oldEnough(new Date('2010-01-02'), 16, at('12:00')), false);
  assert.deepEqual(c.pollChoices([0, 2], 3, true), [0, 2]);
  assert.throws(() => c.pollChoices([0, 2], 3, false));
  assert.throws(() => c.pollChoices([1, 1], 3, true));
  assert.equal(c.hasKeyword(['frog'], 'A FROG, again'), true);
  assert.equal(c.hasKeyword(['frog'], 'frogs'), false);
});

test('poll pictures and disappearing messages', () => {
  const c = require('../dist/core');
  const name = (x) => (x === 'ok' ? x : null);
  assert.deepEqual(c.pollPictures(['ok', 'bad'], 2, name), ['ok', '']);
  assert.throws(() => c.pollPictures(['ok'], 2, name));
  assert.equal(c.vanishAt(0), null);
  assert.equal(c.vanishAt(1, new Date(0)).getTime(), 3600000);
});
