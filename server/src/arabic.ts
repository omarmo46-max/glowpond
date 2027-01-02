// Letters people type interchangeably, and the marks they usually leave out
// (tashkeel and tatweel). Characters in FROM past the end of TO are removed.
export const FROM = 'أإآٱىةؤئ\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652\u0670\u0640';
export const TO = 'اااايهوي';

/** The same folding Postgres does with translate(lower(text), FROM, TO). */
export const fold = (s: string) =>
  [...s.toLowerCase()].map((c) => {
    const i = FROM.indexOf(c);
    return i < 0 ? c : TO[i] ?? '';
  }).join('');
