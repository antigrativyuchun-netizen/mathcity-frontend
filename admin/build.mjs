import { cp, mkdir, readFile, writeFile } from 'node:fs/promises';

const DEFAULT_PROD_SUPA_URL = 'https://jorlwvnjbbzxtvhqcggo.supabase.co';
const DEFAULT_PROD_SUPA_KEY = 'sb_publishable_Skm9Am9RWquzwIj6VNtLPA_5fD1WmLz';

const explicitApiBase = (process.env.MATHCITY_ADMIN_API_BASE_URL || '').trim();
const backendEnv = (process.env.MATHCITY_ADMIN_BACKEND || '').trim().toLowerCase();
const backend = backendEnv || (explicitApiBase ? 'render' : 'supabase');
if (backend !== 'render' && backend !== 'supabase') {
  throw new Error('MATHCITY_ADMIN_BACKEND must be "render" or "supabase".');
}

const rawSupaUrl = ((process.env.SUPABASE_URL || '').trim() || DEFAULT_PROD_SUPA_URL).replace(/\/+$/, '');
const envSupaAnon = (process.env.SUPABASE_ANON_KEY || '').trim();
const isValidClientKey = (val) =>
  /^(eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+|sb_publishable_[A-Za-z0-9_-]+)$/.test(val);

if (envSupaAnon.startsWith('sb_secret_')) {
  throw new Error('Refusing to embed SUPABASE_SERVICE_ROLE_KEY inside public Admin bundle.');
}
const rawSupaAnon = isValidClientKey(envSupaAnon)
  ? envSupaAnon
  : (envSupaAnon ? (console.warn('[MathCity Admin] Ignoring placeholder SUPABASE_ANON_KEY env; using verified publishable key.'), DEFAULT_PROD_SUPA_KEY) : DEFAULT_PROD_SUPA_KEY);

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

if (backend === 'supabase') {
  if (!rawSupaUrl || !rawSupaAnon) {
    throw new Error('Set SUPABASE_URL and SUPABASE_ANON_KEY when building Admin with MATHCITY_ADMIN_BACKEND=supabase.');
  }
  const jwtParts = rawSupaAnon.split('.');
  if (jwtParts.length === 3) {
    try {
      const payload = JSON.parse(Buffer.from(jwtParts[1], 'base64url').toString('utf8'));
      if (payload?.role === 'service_role') {
        throw new Error('Refusing to embed SUPABASE_SERVICE_ROLE_KEY inside public Admin bundle.');
      }
    } catch (e) {
      if (e instanceof Error && e.message.includes('SUPABASE_SERVICE_ROLE_KEY')) throw e;
    }
  }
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
