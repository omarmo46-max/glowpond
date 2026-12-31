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
