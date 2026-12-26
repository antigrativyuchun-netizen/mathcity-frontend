// Resolve literal DOM identifiers to the actual tag in each HTML document.
// The admin has no JS bundler. Each page has its own global script context.
import { mkdtempSync, writeFileSync, readFileSync, rmSync } from 'node:fs'
import { ESLint } from 'eslint'
import { fileURLToPath } from 'node:url'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'

const lint = new ESLint({
  overrideConfigFile: true,
  overrideConfig: {
    rules: {
      'no-dupe-keys': 'error', 'no-dupe-args': 'error',
      'no-self-assign': 'error', 'no-unreachable': 'error',
      'no-constant-condition': 'error', 'no-dupe-class-members': 'error',
      'no-async-promise-executor': 'error', 'no-debugger': 'error'
    }
  },
})
const reports = await lint.lintFiles(['build.mjs', 'release.test.mjs', 'check-types.mjs']
  .map(name => fileURLToPath(new URL(name, import.meta.url))))
const work = mkdtempSync(join(tmpdir(), 'mathcity-types-'))
try {
  for (const page of ['index', 'delete-account', 'delete-account-staging', 'privacy-policy']) {
    const html = readFileSync(new URL('./' + page + '.html', import.meta.url), 'utf8')
    const tags = new Map()
    const markup = html.replace(/<!--[\s\S]*?-->/g, '').replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, '')
    for (const [, tag, id] of markup.matchAll(/<([a-z]+)\b[^>]*?\sid="([\w-]+)"/gi)) {
      if (!tags.has(id)) tags.set(id, tag)
      else if (tags.get(id) !== tag) throw new Error('Conflicting element tags for ' + id)
    }
    const declarations = Array.from(tags, ([id, tag]) =>
      'getElementById(id: "' + id + '"): HTMLElementTagNameMap["' + tag + '"] | null;')
    writeFileSync(join(work, 'elements.d.ts'), 'interface Document {\n' + declarations.join('\n') + '\n}\n')
    const js = Array.from(html.matchAll(/<script>([\s\S]*?)<\/script>/gi), match => match[1]).join('\n')
    reports.push(...await lint.lintText(js, { filePath: page + '.js' }))
    writeFileSync(join(work, page + '.js'), js)
    const args = ['--noEmit', '--allowJs', '--checkJs', '--target', 'es2023', 'elements.d.ts', page + '.js']
    const inputTypes = new URL('./globals.d.ts', import.meta.url)
    args.push(fileURLToPath(inputTypes), fileURLToPath(new URL('three-addons.d.ts', import.meta.url)))
    const run = spawnSync(process.env.TSC || 'tsc', args, { cwd: work, stdio: 'inherit' })
    if (run.error) throw run.error
    if (run.status !== 0) process.exitCode = 1
  }
  if (reports.some(report => report.errorCount)) {
    console.error((await lint.loadFormatter('stylish')).format(reports))
    process.exitCode = 1
  }
} finally {
  rmSync(work, { recursive: true, force: true })
}
