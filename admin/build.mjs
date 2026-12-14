import { cp, mkdir, readFile, writeFile } from 'node:fs/promises';

const backend = (process.env.MATHCITY_ADMIN_BACKEND || 'render').trim().toLowerCase();
if (backend !== 'render' && backend !== 'supabase') {
  throw new Error('MATHCITY_ADMIN_BACKEND must be "render" or "supabase".');
}

const rawSupaUrl = (process.env.SUPABASE_URL || '').trim().replace(/\/+$/, '');
const rawSupaAnon = (process.env.SUPABASE_ANON_KEY || '').trim();
const configuredUrl =
  (process.env.MATHCITY_ADMIN_API_BASE_URL || '').trim() ||
  (backend === 'supabase' && rawSupaUrl ? `${rawSupaUrl}/functions/v1/mathcity-admin` : '');

if (!configuredUrl) {
  throw new Error('Set MATHCITY_ADMIN_API_BASE_URL (or SUPABASE_URL when BACKEND=supabase) to a verified HTTPS API base.');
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
await cp(new URL('./assets/', import.meta.url), new URL('assets/', output), { recursive: true });
await writeFile(new URL('index.html', output), html);
await writeFile(new URL('backend-config.js', output), backendConfig);
