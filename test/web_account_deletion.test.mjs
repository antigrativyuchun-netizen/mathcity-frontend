import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const root = fileURLToPath(new URL('../', import.meta.url));
const staging = 'https://szloqepqhpaydjfjaedw.supabase.co';
const production = 'https://jorlwvnjbbzxtvhqcggo.supabase.co';
const page = readFileSync(join(root, 'web/account-deletion.html'), 'utf8');
const script = page.split('<script>')[1].split('</script>')[0];

function readConfig(file) {
  const window = {};
  vm.runInNewContext(readFileSync(file, 'utf8'), { window });
  return window.__MATHCITY_CONFIG__;
}

function loadForm(config, respond) {
  const fields = Object.fromEntries([...page.matchAll(/id="([^"]+)"/g)].map(([, id]) => [id, {
    value: '',
    setAttribute(name, value) { this[name] = value; },
    removeAttribute(name) { delete this[name]; },
    addEventListener(type, callback) { this[type] = callback; },
    reset() { this.wasReset = true; },
  }]));
  const calls = [];
  const context = {
    window: { __MATHCITY_CONFIG__: config, crypto: { randomUUID } },
    document: { getElementById: id => fields[id] },
    async fetch(url, init) {
      calls.push({ url, init });
      if (respond) return respond(url, init);
      return Response.json(context.receipt, { status: 202 });
    },
  };
  vm.runInNewContext(script, context);
  fields.identifier.value = ' test-user ';
  fields.requesterRole.value = 'USER';
  fields.confirmCheck.checked = true;
  return {
    fields, calls,
    owner(confirm = 'teststudent') {
      fields.ownerLogin.value = 'TestStudent';
      fields.confirmLogin.value = confirm;
      fields.ownerPassword.value = 'fixture';
      fields.ownerCheck.checked = true;
      return fields.ownerForm.submit({ preventDefault() {} });
    },
    submit(requestId) {
      context.receipt = { success: true, status: 'PENDING', requestId };
      return fields.deletionForm.submit({ preventDefault() {} });
    },
  };
}

test('web builds use the same project for Dart and account requests', async t => {
  const cwd = mkdtempSync(join(tmpdir(), 'mathcity-web-test-'));
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  mkdirSync(join(cwd, 'scripts'));
  for (const file of ['build_web.sh', 'scripts/run-staging.sh', 'scripts/build-web-client.sh']) {
    cpSync(join(root, file), join(cwd, file));
  }
  // Run both wrappers in isolation and capture their flags without building or connecting.
  writeFileSync(join(cwd, 'flutter'), [
    '#!/usr/bin/env bash',
    'set -eu',
    'if [[ "$1" != build ]]; then exit 0; fi',
    'out=$(printf "%s\\n" "$@" | sed -n "s/^--output=//p")',
    'mkdir -p "$out"',
    'printf "%s\\n" "$@" > "$out/args"',
  ].join('\n'), { mode: 0o755 });
  const env = { PATH: cwd + ':' + process.env.PATH, STAGING_SUPABASE_ANON_KEY: 'sb_publishable_fixture' };
  const token = (role, ref) => 'test.' + Buffer.from(JSON.stringify({ role, ref })).toString('base64url') + '.fixture';
  const prodRef = new URL(production).hostname.split('.')[0];
  for (const [args, output, project, overrides] of [
    [['scripts/run-staging.sh', 'build-web'], 'build/families-web', staging, {}],
    [['build_web.sh'], 'build/web', production, {}],
    [['build_web.sh'], 'build/web', production, { SUPABASE_ANON_KEY: token('anon', prodRef) }],
  ]) {
    execFileSync('bash', args, { cwd, env: { ...env, ...overrides } });
    const config = readConfig(join(cwd, output, 'backend-config.js'));
    const flags = readFileSync(join(cwd, output, 'args'), 'utf8').split('\n');
    assert.equal(config.SUPABASE_URL, project);
    assert.ok(flags.includes('--dart-define=SUPABASE_URL=' + project));
    assert.ok(flags.includes('--dart-define=SUPABASE_ANON_KEY=' + config.SUPABASE_ANON_KEY));
    const form = loadForm(config);
    form.fields.confirmCheck.checked = false;
    await form.submit();
    assert.equal(form.calls.length, 0);
    form.fields.confirmCheck.checked = true;
    await form.submit();
    assert.equal(form.fields.statusMsg.className, 'err');
    assert.equal(form.fields.deletionForm.wasReset, undefined);
    assert.equal(form.calls[0].url, project + '/functions/v1/mathcity-v1/settings/account-deletion-request');
    form.fields.requesterRole.value = 'PARENT_GUARDIAN';
    await form.submit('test-receipt');
    assert.equal(form.fields.statusMsg.className, 'ok');
    assert.equal(form.fields.deletionForm.wasReset, true);
    assert.equal(form.calls[1].url, project + '/functions/v1/mathcity-v1/settings/parent-delete-request');
    const { init } = form.calls[1];
    assert.ok(init.headers.apikey === config.SUPABASE_ANON_KEY);
    assert.equal(init.credentials, 'omit');
    assert.equal(init.redirect, 'error');
    assert.deepEqual(JSON.parse(init.body), { identifier: 'test-user' });
  }
  for (const [args, overrides] of [
    [['scripts/run-staging.sh', 'build-web', '--dart-define=BACKEND=render'], {}],
    [['scripts/run-staging.sh', 'build-web'], { STAGING_SUPABASE_ANON_KEY: 'sb_secret_fixture' }],
    [['build_web.sh'], { SUPABASE_URL: staging }],
    [['build_web.sh'], { SUPABASE_ANON_KEY: token('service_role', prodRef) }],
    [['build_web.sh'], { SUPABASE_ANON_KEY: token('anon', 'other-project') }],
  ]) {
    const result = spawnSync('bash', args, { cwd, env: { ...env, ...overrides } });
    assert.equal(result.status, 1);
  }
});

const stagingConfig = {
  BACKEND: 'supabase', SUPABASE_URL: staging,
  API_BASE_URL: staging + '/functions/v1/mathcity-v1',
  SUPABASE_ANON_KEY: 'sb_publishable_fixture',
};

test('retries after a lost response reuse the same key and display the stored receipt', async () => {
  let attempts = 0;
  const form = loadForm(stagingConfig, () => {
    if (++attempts === 1) throw new Error('response lost');
    return Response.json({
      success: true, status: 'PENDING', requestId: 'trace', receiptId: 'stored',
    }, {status: 202});
  });
  await form.submit();
  assert.equal(form.fields.statusMsg.className, 'err');
  await form.submit();
  const key = i => form.calls[i].init.headers['Idempotency-Key'];
  assert.ok(key(0));
  assert.equal(key(0), key(1));
  assert.match(form.fields.statusMsg.textContent, /stored/);
  form.fields.reason.value = 'updated';
  await form.submit();
  assert.notEqual(key(1), key(2));
});

test('a repeated intake shows the existing receipt for that role on this page', async () => {
  const form = loadForm(stagingConfig);
  await form.submit('first');
  await form.submit('second');
  assert.equal(form.calls.length, 1);
  assert.match(form.fields.statusMsg.textContent, /first/);
  form.fields.requesterRole.value = 'PARENT_GUARDIAN';
  await form.submit('third');
  assert.equal(form.calls.length, 2);
});

test('staging self-deletion requires matching confirmation and a fresh verified owner', async () => {
  const form = loadForm(stagingConfig, url => url.endsWith('/auth/login')
    ? Response.json({success: true, data: {user: {username: 'someoneelse'}, accessToken: 'fixture'}})
    : assert.fail('wrong owner must never reach DELETE'));
  await form.owner('different');
  assert.equal(form.calls.length, 0);
  await form.owner();
  assert.equal(form.calls.length, 1);
  assert.equal(form.fields.ownerPassword.value, '');
  assert.equal(form.fields.ownerStatus.className, 'err');
  assert.equal(form.fields.ownerCheck.checked, false);
  const unavailable = loadForm({...stagingConfig, BACKEND: 'invalid'});
  assert.equal(unavailable.fields.ownerForm.submit, undefined);
});

test('only one DELETE with no target ID is sent after fresh staging authentication', async () => {
  const form = loadForm(stagingConfig, url => url.endsWith('/auth/login')
    ? Response.json({success: true, data: {user: {username: 'teststudent'}, accessToken: 'fixture'}})
    : Response.json({success: true, deleted: true, storageWarnings: 0}));
  const pending = form.owner();
  await form.fields.ownerForm.submit({ preventDefault() {} });
  await pending;
  assert.equal(form.calls.length, 2);
  const {url, init} = form.calls[1];
  assert.equal(url, stagingConfig.API_BASE_URL + '/auth/account');
  assert.equal(init.method, 'DELETE');
  assert.equal(init.headers.Authorization, 'Bearer fixture');
  assert.equal(init.body, undefined);
  assert.equal(init.redirect, 'error');
  assert.equal(form.fields.ownerStatus.className, 'ok');
  assert.equal(form.fields.deleteOwner.disabled, true);
});

test('rejection and incomplete file deletion are never presented as successful', async () => {
  for (const rejected of [true, false]) {
    const form = loadForm(stagingConfig, url => {
      if (rejected) return Response.json({}, {status: 401});
      return url.endsWith('/auth/login')
        ? Response.json({success: true, data: {user: {username: 'teststudent'}, accessToken: 'fixture'}})
        : Response.json({success: true, deleted: true, storageWarnings: 1});
    });
    await form.owner();
    assert.equal(form.calls.length, rejected ? 1 : 2);
    assert.equal(form.fields.ownerStatus.className, 'err');
    assert.equal(form.fields.deleteOwner.disabled, false);
  }
});

test('unconfigured, foreign and mismatched web projects cannot submit', async () => {
  for (const cfg of [
    readConfig(join(root, 'web/backend-config.js')),
    { SUPABASE_URL: 'https://unknown.invalid', API_BASE_URL: 'https://unknown.invalid/functions/v1/mathcity-v1' },
    { SUPABASE_URL: staging, API_BASE_URL: production + '/functions/v1/mathcity-v1' },
  ]) {
    const form = loadForm({ BACKEND: 'supabase', SUPABASE_ANON_KEY: 'sb_publishable_fixture', ...cfg });
    await form.submit();
    assert.equal(form.fields.submitBtn.disabled, true);
    assert.equal(form.calls.length, 0);
  }
});
