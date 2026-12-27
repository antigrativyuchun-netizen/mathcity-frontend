import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('./privacy-policy.html', import.meta.url), 'utf8');
const script = html.split('<script>')[1].split('</script>')[0];

// 1. Badges: Uzbekistan 18+ present, old generic 16+ hero badges removed.
assert.ok(html.includes('Oflayn darslar 6+ · O‘zbekistonda bulutli hisob 18+'));
assert.ok(html.includes('Offline lessons 6+ · Cloud accounts in Uzbekistan 18+'));
assert.ok(!html.includes('>Oflayn darslar 6+ · Bulutli hisob 16+<'));
assert.ok(!html.includes('>Offline lessons 6+ · Cloud accounts 16+<'));

// 2. Consistent last-updated dates in both languages.
assert.ok(html.includes('2026-yil 27-dekabr'));
assert.ok(html.includes('December 27, 2026'));

// 3. Required UZ & EN Uzbekistan 18+ account rule texts (not app rating).
assert.ok(html.includes('O‘zbekistonda bulutli hisob ochish yoki unga kirish uchun foydalanuvchi kamida'));
assert.ok(html.includes('18 yoshda bo‘lishi kerak. Bu qoida Google orqali kirishga ham tegishli.'));
assert.ok(html.includes('6–17 yoshdagi foydalanuvchilar hisob'));
assert.ok(html.includes('Under MathCity AI’s account rules, users in Uzbekistan must be at least 18'));
assert.ok(html.includes('This includes signing in with Google. Users aged 6–17 can use offline lessons'));

// 4. Required UZ & EN "Hududim" sections & TOC anchor links.
assert.ok(html.includes('href="#uz-hudud"'));
assert.ok(html.includes('id="uz-hudud"'));
assert.ok(html.includes('href="#en-hudud"'));
assert.ok(html.includes('id="en-hudud"'));
assert.ok(html.includes('«Hududim» — O‘zbekistondagi 18 yoshga to‘lgan, tizimga kirgan'));
assert.ok(html.includes('MathCity AI bu tanlovni serverga yubormaydi va reytingda ko‘rsatmaydi.'));
assert.ok(html.includes('“Hududim” is an optional profile feature for signed-in users aged 18 or over'));
assert.ok(html.includes('MathCity AI does not send this selection to its servers or display it on leaderboards.'));

// 5. Country code vs Hududim separation & contact/deletion links preserved.
assert.ok(html.includes('Mamlakat kodi va «Hududim» farqi'));
assert.ok(html.includes('Account country code vs “Hududim”'));
assert.ok(html.includes('antigrativyuchun@gmail.com'));
assert.ok(html.includes('/delete-account'));
assert.ok(html.includes('/delete-account-staging'));

// 6. All TOC anchors resolve to existing section IDs in the document.
for (const [, anchorId] of html.matchAll(/href="#([a-z-]+)"/g)) {
  assert.ok(html.includes(`id="${anchorId}"`), `Missing target section for #${anchorId}`);
}

// 7. Script language switcher (?lang=en / ?lang=uz) and theme toggle work cleanly.
for (const [search, expectedLang] of [['', 'uz'], ['?lang=en', 'en'], ['?lang=uz', 'uz']]) {
  const storage = new Map();
  const makeEl = () => {
    const classes = new Set();
    const attrs = new Map();
    const handlers = {};
    return {
      textContent: '',
      href: '',
      lang: '',
      classList: {
        toggle(c, force) {
          if (force) classes.add(c);
          else classes.delete(c);
        },
        contains: (c) => classes.has(c),
      },
      setAttribute: (k, v) => attrs.set(k, String(v)),
      getAttribute: (k) => attrs.get(k) ?? null,
      addEventListener: (t, fn) => { handlers[t] = fn; },
      click: () => handlers.click?.(),
    };
  };
  const els = Object.fromEntries(
    ['btn-uz', 'btn-en', 'lang-uz', 'lang-en', 'navDeleteLink', 'footerCopy', 'footerPrivacy', 'footerDelete', 'themeToggle']
      .map((id) => [id, makeEl()]),
  );
  const docEl = makeEl();
  const ctx = {
    window: { location: { search } },
    localStorage: {
      getItem: (k) => storage.get(k) ?? null,
      setItem: (k, v) => storage.set(k, String(v)),
    },
    document: {
      documentElement: docEl,
      getElementById: (id) => els[id],
    },
    URLSearchParams,
  };
  vm.runInNewContext(script, ctx);
  assert.equal(docEl.lang, expectedLang);
  assert.equal(els['lang-en'].classList.contains('hidden'), expectedLang !== 'en');
  assert.equal(els['lang-uz'].classList.contains('hidden'), expectedLang === 'en');
  assert.equal(docEl.getAttribute('data-theme'), 'light');
  els.themeToggle.click();
  assert.equal(docEl.getAttribute('data-theme'), 'dark');
}

console.log('Privacy policy UZ/EN 18+, Hududim, TOC anchors, and script checks OK');
