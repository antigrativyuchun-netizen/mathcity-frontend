import { cp, mkdir, readFile, writeFile } from 'node:fs/promises';

const DEFAULT_PROD_SUPA_URL = 'https://jorlwvnjbbzxtvhqcggo.supabase.co';
const DEFAULT_PROD_SUPA_KEY = 'sb_publishable_Skm9Am9RWquzwIj6VNtLPA_5fD1WmLz';

const explicitApiBase = (process.env.MATHCITY_ADMIN_API_BASE_URL || '').trim();
const backendEnv = (process.env.MATHCITY_ADMIN_BACKEND || '').trim().toLowerCase();
const isSupabaseApi = explicitApiBase.endsWith('.supabase.co/functions/v1/mathcity-admin');
const backend = backendEnv || (explicitApiBase && !isSupabaseApi ? 'render' : 'supabase');
if (backend !== 'render' && backend !== 'supabase') {
  throw new Error('MATHCITY_ADMIN_BACKEND must be "render" or "supabase".');
}

const rawSupaUrl = ((process.env.SUPABASE_URL || '').trim() || DEFAULT_PROD_SUPA_URL).replace(/\/+$/, '');
const envSupaAnon = (process.env.SUPABASE_ANON_KEY || '').trim();
const rawSupaAnon = envSupaAnon || DEFAULT_PROD_SUPA_KEY;
if (backend === 'supabase') {
  const stagingUrl = 'https://szloqepqhpaydjfjaedw.supabase.co';
  const production = rawSupaUrl === DEFAULT_PROD_SUPA_URL;
  if (!production && rawSupaUrl !== stagingUrl) throw new Error('Unapproved Supabase project.');
  if (!production && rawSupaAnon === DEFAULT_PROD_SUPA_KEY) {
    throw new Error('Staging requires its own publishable key.');
  }
  if (explicitApiBase && explicitApiBase !== rawSupaUrl + '/functions/v1/mathcity-admin') {
    throw new Error('Admin and account deletion must use the same Supabase project.');
  }
  if (!/^sb_publishable_[a-zA-Z0-9_-]+$/.test(rawSupaAnon)) {
    const parts = rawSupaAnon.split('.');
    if (parts.length !== 3 || !parts.every((part) => /^[a-zA-Z0-9_-]+$/.test(part))) {
      throw new Error('Expected a Supabase publishable key or anon JWT.');
    }
    let payload;
    try {
      payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
    } catch {
      throw new Error('Invalid public JWT.');
    }
    if (payload?.role !== 'anon' || payload?.ref !== new URL(rawSupaUrl).hostname.split('.')[0]) {
      throw new Error('Expected an anon JWT for the selected project.');
    }
  }
}

const configuredUrl =
  explicitApiBase ||
  (backend === 'supabase' ? `${rawSupaUrl}/functions/v1/mathcity-admin` : '');

if (!configuredUrl) {
  throw new Error('Set MATHCITY_ADMIN_API_BASE_URL or SUPABASE_URL to a verified HTTPS API base.');
}

const api = new URL(configuredUrl);
if (
  api.protocol !== 'https:' ||
  api.username ||
  api.password ||
  api.search ||
  api.hash ||
  !/^\/[A-Za-z0-9/_-]*$/.test(api.pathname)
) {
  throw new Error('The API base must be a public HTTPS URL without credentials, a query or a fragment.');
}

const source = await readFile(new URL('./index.html', import.meta.url), 'utf8');
const apiMeta = /<meta name="api-base-url" content="[^"]*">/g;
if ([...source.matchAll(apiMeta)].length !== 1) throw new Error('Expected one API configuration tag.');
const apiBase = api.href.replace(/\/+$/, '');
const html = source.replace(apiMeta, `<meta name="api-base-url" content="${apiBase}">`);

const configPayload =
  backend === 'supabase'
    ? {
      BACKEND: 'supabase',
      API_BASE_URL: apiBase,
      SUPABASE_URL: rawSupaUrl,
      SUPABASE_ANON_KEY: rawSupaAnon,
    }
    : {
      BACKEND: 'render',
      API_BASE_URL: apiBase,
    };

const backendConfig = `window.__MATHCITY_CONFIG__ = Object.freeze(${JSON.stringify(configPayload)});\nconsole.info('[MathCity Admin] Active backend:', ${JSON.stringify(backend)});\n`;

const output = new URL('./dist/', import.meta.url);
await mkdir(output, { recursive: true });
await mkdir(new URL('privacy-policy/', output), { recursive: true });
await mkdir(new URL('delete-account/', output), { recursive: true });
await cp(new URL('./assets/', import.meta.url), new URL('assets/', output), { recursive: true });
await writeFile(new URL('index.html', output), html);
await writeFile(new URL('backend-config.js', output), backendConfig);

const privacyHtml = await readFile(new URL('./privacy-policy.html', import.meta.url), 'utf8');
const deleteAccountHtml = await readFile(new URL('./delete-account.html', import.meta.url), 'utf8');
await writeFile(new URL('privacy-policy.html', output), privacyHtml);
await writeFile(new URL('privacy-policy/index.html', output), privacyHtml);
await writeFile(new URL('delete-account.html', output), deleteAccountHtml);
await writeFile(new URL('delete-account/index.html', output), deleteAccountHtml);

const stagingDeleteHtml = await readFile(new URL('./delete-account-staging.html', import.meta.url), 'utf8');
const stagingConfigJs = await readFile(new URL('./backend-config-staging.js', import.meta.url), 'utf8');
if (
  !stagingConfigJs.includes('https://szloqepqhpaydjfjaedw.supabase.co') ||
  !/sb_publishable_[A-Za-z0-9_-]+/.test(stagingConfigJs) ||
  /sb_secret_|service_role/i.test(stagingConfigJs)
) {
  throw new Error('Invalid staging config: requires szloqepqhpaydjfjaedw and a publishable key only.');
}
await mkdir(new URL('delete-account-staging/', output), { recursive: true });
await writeFile(new URL('backend-config-staging.js', output), stagingConfigJs);
await writeFile(new URL('delete-account-staging.html', output), stagingDeleteHtml);
await writeFile(new URL('delete-account-staging/index.html', output), stagingDeleteHtml);
