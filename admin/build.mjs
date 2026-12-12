import { cp, mkdir, readFile, writeFile } from 'node:fs/promises';

const backend = (process.env.MATHCITY_ADMIN_BACKEND || 'render').trim().toLowerCase();
if (backend !== 'render') {
  throw new Error('Supabase admin routes and server-side role checks are not ready; refusing to build a fallback to Render.');
}

const configuredUrl = process.env.MATHCITY_ADMIN_API_BASE_URL;
if (!configuredUrl) throw new Error('Set MATHCITY_ADMIN_API_BASE_URL to the verified HTTPS API base.');

const api = new URL(configuredUrl);
if (api.protocol !== 'https:' || api.username || api.password || api.search || api.hash ||
    !/^\/[A-Za-z0-9/_-]*$/.test(api.pathname)) {
  throw new Error('The API base must be a public HTTPS URL without credentials, a query or a fragment.');
}

const source = await readFile(new URL('./index.html', import.meta.url), 'utf8');
const apiMeta = /<meta name="api-base-url" content="[^"]*">/g;
if ([...source.matchAll(apiMeta)].length !== 1) throw new Error('Expected one API configuration tag.');
const apiBase = api.href.replace(/\/+$/, '');
const html = source.replace(apiMeta, `<meta name="api-base-url" content="${apiBase}">`);
const backendConfig = `window.__MATHCITY_CONFIG__ = Object.freeze({BACKEND: 'render', API_BASE_URL: ${JSON.stringify(apiBase)}});\nconsole.info('[MathCity Admin] Active backend: render');\n`;

const output = new URL('./dist/', import.meta.url);
await mkdir(output, { recursive: true });
await cp(new URL('./assets/', import.meta.url), new URL('assets/', output), { recursive: true });
await writeFile(new URL('index.html', output), html);
await writeFile(new URL('backend-config.js', output), backendConfig);
