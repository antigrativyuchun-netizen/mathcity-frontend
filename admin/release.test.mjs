import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import vm from 'node:vm'
const base = 'https://jorlwvnjbbzxtvhqcggo.supabase.co'
const src = readFileSync(new URL('./delete-account.html', import.meta.url), 'utf8')
const code = src.split('<script>')[1].split('</script>')[0]
for (const url of [base, 'https://szloqepqhpaydjfjaedw.supabase.co', 'https://other.invalid', '']) {
  const elements = Object.fromEntries([...src.matchAll(/id="([\w-]+)"/g)].map(m => [m[1], make()]))
  function make() { return { value: '', style: {}, textContent: '', addEventListener(type, handler) { this[type] = handler }, setAttribute() { }, removeAttribute() { }, append() { }, replaceChildren() { }, focus() { }, reset() { } } }
  let success = false
  const calls = []
  const context = {
    window: { location: { search: '?lang=en' }, __MATHCITY_CONFIG__: { SUPABASE_URL: url, SUPABASE_ANON_KEY: 'public-fixture' } },
    localStorage: { getItem() { }, setItem() { } }, document: { getElementById: id => elements[id], createElement: () => make(), documentElement: make() },
    fetch: async (addr, init) => { calls.push({ addr, init }); return Response.json(success ? { success: true, status: 'PENDING', requestId: 'test-receipt' } : { success: false }, { status: success ? 202 : 503 }) },
    URLSearchParams,
  }
  vm.runInNewContext(code, context)
  elements.identifier.value = 'test-account'
  elements.confirmCheck.checked = true
  elements.requesterRole.value = 'USER'
  const submit = () => elements.deletionForm.submit({ preventDefault() { } })
  await submit()
  if (!url.includes('supabase.co')) {
    assert.equal(calls.length, 0)
    assert.equal(elements.submitBtn.disabled, true)
    continue
  }
  assert.match(elements.statusBox.className, /err/)
  assert.equal(calls[0].addr, url + '/functions/v1/mathcity-v1/settings/account-deletion-request')
  elements.requesterRole.value = 'PARENT_GUARDIAN'
  success = true
  await submit()
  assert.equal(calls[1].addr, url + '/functions/v1/mathcity-v1/settings/parent-delete-request')
  assert.equal(calls[1].init.redirect, 'error')
  assert.match(elements.statusBox.className, /ok/)
}
console.log('Owner and guardian routes, failure and pending states, prod/staging selection, missing or foreign config guards OK')

// Verify delete-account-staging.html strictly rejects production & secret keys and targets staging only.
const stgSrc = readFileSync(new URL('./delete-account-staging.html', import.meta.url), 'utf8')
const stgCode = stgSrc.split('<script>')[1].split('</script>')[0]
for (const [url, key, allow] of [
  [base, 'sb_publishable_fixture', false],
  ['https://szloqepqhpaydjfjaedw.supabase.co', 'sb_secret_bad', false],
  ['https://szloqepqhpaydjfjaedw.supabase.co', 'sb_publishable_fixture', true],
]) {
  const elements = Object.fromEntries([...stgSrc.matchAll(/id="([\w-]+)"/g)].map(m => [m[1], make()]))
  function make() { return { value: '', style: {}, textContent: '', innerHTML: '', addEventListener(type, handler) { this[type] = handler }, setAttribute() { }, removeAttribute() { }, append() { }, replaceChildren() { }, focus() { }, reset() { } } }
  const calls = []
  const context = {
    window: { location: { search: '?lang=uz' }, __MATHCITY_STAGING_CONFIG__: { BACKEND: 'supabase', SUPABASE_URL: url, SUPABASE_ANON_KEY: key } },
    localStorage: { getItem() { }, setItem() { } }, document: { getElementById: id => elements[id], createElement: () => make(), documentElement: make() },
    crypto: { randomUUID: () => '11111111-2222-4333-8444-555555555555' },
    fetch: async (addr, init) => { calls.push({ addr, init }); return Response.json({ success: true, status: 'PENDING', receiptId: 'stg-rcpt-1' }, { status: 202 }) },
    URLSearchParams,
  }
  vm.runInNewContext(stgCode, context)
  elements.identifier.value = 'staging-tester'
  elements.confirmCheck.checked = true
  elements.requesterRole.value = 'USER'
  await elements.deletionForm.submit({ preventDefault() { } })
  if (!allow) {
    assert.equal(calls.length, 0)
    assert.equal(elements.submitBtn.disabled, true)
  } else {
    assert.equal(calls.length, 1)
    assert.equal(calls[0].addr, 'https://szloqepqhpaydjfjaedw.supabase.co/functions/v1/mathcity-v1/settings/account-deletion-request')
    assert.equal(calls[0].init.headers['Idempotency-Key'], '11111111-2222-4333-8444-555555555555')
    assert.match(elements.statusBox.className, /ok/)
  }
}
console.log('Staging-only delete-account-staging.html isolation & idempotency checks OK')

// Exercise public build configuration without touching admin/dist or using real keys.
import { mkdtempSync, cpSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'
const dir = mkdtempSync(join(tmpdir(), 'mathcity-admin-'))
try {
  for (const file of ['build.mjs', 'index.html', 'privacy-policy.html', 'delete-account.html', 'delete-account-staging.html', 'backend-config-staging.js', 'assets']) {
    cpSync(new URL('./' + file, import.meta.url), join(dir, file), { recursive: true })
  }
  function build(env) {
    return spawnSync(process.execPath, ['build.mjs'], { cwd: dir, env, encoding: 'utf8' }).status
  }
  const stage = 'https://szloqepqhpaydjfjaedw.supabase.co'
  const url = base + '/functions/v1/mathcity-admin'
  assert.equal(build({ MATHCITY_ADMIN_API_BASE_URL: url }), 0)
  assert.ok(readFileSync(join(dir, 'dist/backend-config.js'), 'utf8').includes(url))
  const stgCfg = readFileSync(join(dir, 'dist/backend-config-staging.js'), 'utf8')
  assert.ok(stgCfg.includes(stage) && !stgCfg.includes(base) && !stgCfg.includes('sb_secret_'))
  for (const page of ['index', 'privacy-policy', 'delete-account', 'delete-account-staging']) {
    const html = readFileSync(join(dir, 'dist', page + '.html'), 'utf8')
    for (const [, script] of html.matchAll(/<script>([\s\S]*?)<\/script>/gi)) {
      new vm.Script(script)
    }
  }
  for (const key of ['invalid', 'sb_secret_fixture', 'x.invalid.z',
    'a.' + Buffer.from(JSON.stringify({ role: 'service_role' })).toString('base64url') + '.z']) {
    assert.equal(build({ SUPABASE_ANON_KEY: key }), 1)
  }
  assert.equal(build({ SUPABASE_URL: stage }), 1)
  const staging = { SUPABASE_URL: stage, SUPABASE_ANON_KEY: 'sb_publishable_fixture' }
  assert.equal(build({ ...staging, MATHCITY_ADMIN_API_BASE_URL: url }), 1)
  assert.equal(build(staging), 0)
  const config = readFileSync(join(dir, 'dist/backend-config.js'), 'utf8')
  assert.ok(config.includes(stage) && !config.includes(base))
} finally {
  rmSync(dir, { recursive: true, force: true })
}
console.log('Admin scripts and environment isolation passed')
