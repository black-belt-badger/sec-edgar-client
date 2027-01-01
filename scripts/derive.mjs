// Checkout-only. Node's standard library handles UTF-8, digests and SVG.
import * as fs from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { createHash } from 'node:crypto'
import { promisify } from 'node:util'
import { execFile } from 'node:child_process'
import { tmpdir } from 'node:os'

const hash = data => createHash('sha256').update(data).digest('hex')
const sorted = obj => Object.fromEntries(Object.keys(obj).sort().map(k => [k, obj[k]]))
const json = obj => JSON.stringify(obj, null, 2) + '\n'
const check = (ok, message) => { if (!ok) throw new Error(message) }
const inputs = {}
const evidence = 'design/evidence/'
const requirements = 'design/requirements/'
const driver = 'scripts/derive.mjs'
const command = 'node scripts/derive.mjs --offline --write'
const code = s => '`' + s + '`'
const escape = s => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')

function file(path) {
  for (let p = path; p !== '.' && p !== dirname(p); p = dirname(p)) {
    const stat = fs.lstatSync(p, {throwIfNoEntry: false})
    check(stat && (p === path ? stat.isFile() : stat.isDirectory()), 'missing or wrong type ' + p)
  }
  return fs.readFileSync(path)
}
function read(path) {
  const bytes = file(path)
  inputs[path] = hash(bytes)
  return bytes.toString('utf8')
}
const table = (path, header = true) => read(path).trimEnd().split('\n')
  .slice(Number(header)).map(row => row.split('\t'))
const rows = name => table(evidence + name + '.tsv')

// Compare multisets. A correct total can conceal both a loss and a duplicate.
function same(label, expected, actual) {
  const counts = new Map()
  function count(row, n) {
    const key = JSON.stringify(row)
    counts.set(key, (counts.get(key) || 0) + n)
  }
  expected.forEach(row => count(row, 1))
  actual.forEach(row => count(row, -1))
  const diff = [...counts].filter(([, n]) => n).sort((a, b) => b[1] - a[1])
  if (diff.length) throw new Error(label + ' ' + diff.map(([row, n]) =>
    (n > 0 ? 'missing ' : 'unexpected ') + row).join(', '))
}

function expand(group) {
  return group.split(' ').flatMap(part => {
    if (!/^(API|CLIENT|DEMO|USE)-/.test(part)) return [part]
    const [prefix, numbers] = part.split('-')
    return numbers.split('/').flatMap(range => {
      const [a, b = a] = range.split('–').map(Number)
      return Array.from({length: b - a + 1}, (_, i) => prefix + '-' + String(a + i).padStart(2, '0'))
    })
  })
}

// Resolve each approved owner through the compiler inventory. Caller duties
// have no declaration, so the key comparison also rejects invented owners.
function checkOwners(owners, authority, declarations, support) {
  const local = authority.filter(([, , , owner]) => owner !== 'Caller')
  check(owners && typeof owners === 'object' && !Array.isArray(owners), 'missing owner records')
  same('owner ID', local.map(([id]) => id), Object.keys(owners))
  for (const [id, , , owner] of local) {
    const qualified = 'SEC.Edgar.Client.Internal.' + owner
    const symbol = qualified.split('.').at(-1)
    // The public module re-exports definitions from the internal library.
    const matches = declarations.filter(([ctx, mod, , kind, signature]) =>
      ctx === 'lib:client-internal' && kind === 'TYPE SIGNATURES' &&
      mod + '.' + symbol === qualified && signature.startsWith(symbol + ' ::'))
    check(matches.length === 1, 'missing or ambiguous owner declaration ' + id + ' ' + qualified)
    const [[context, , path]] = matches
    check(support.some(([ctx, scope]) => ctx === context && expand(scope).includes(id.split('.')[0])),
      'owner outside context scope ' + id)
    const fields = typeof owners[id] === 'string' ? owners[id].split(' / ') : []
    check(fields.length === 3, 'invalid owner record ' + id)
    check(fields[0] === context, 'owner context differs ' + id)
    check(fields[1] === path, 'owner source differs ' + id)
    check(fields[2] === symbol, 'owner symbol differs ' + id)
  }
}

// Ordered selection from the pinned Cabal plan. Keep this independent of
// the editable receipt. After preparation, check-views.mjs --plan verifies
// the direct dependencies and their labels against the resolved units.
function checkBuild(build) {
  const selected = [
    ['tutorials', 'sec-edgar-client', 'version 0.1.3.1',
      'exe:edgar-tutorials depends on sec-edgar-client-0.1.3.1-inplace'],
    ['sec-edgar-client', 'client-internal', 'version 0.1.3.1',
      'lib depends on sec-edgar-client-0.1.3.1-inplace-client-internal'],
    ['client-internal', 'sec-edgar-api', 'version 0.1.3.1',
      'lib:client-internal depends on sec-edgar-api-0.1.3.1-dfd868807dfe331fed7b5287ff1fa984392a4699e0ccb549cf6f8a3f7d01bc2f']
  ]
  check(Array.isArray(build) && build.length >= selected.length, 'missing build edge')
  check(build.length === selected.length, 'unexpected build edge')
  const labels = ['source', 'target', 'version', 'unit evidence']
  selected.forEach((expected, i) => {
    const row = build[i]
    check(Array.isArray(row) && row.length === labels.length, 'invalid build edge ' + (i + 1))
    expected.forEach((value, j) =>
      check(row[j] === value, 'build ' + labels[j] + ' differs at edge ' + (i + 1) + ', expected ' + value))
  })
}

function inventory(run) {
  const claims = table(requirements + 'requirements.tsv')
  const ids = claims.map(row => row[0])
  const base = id => id.split('.')[0]
  const revision = key => ids.find(id => base(id) === key)
  const authority = rows('authority')
  same('requirement ID', authority.map(r => base(r[0])), ids.map(base))
  same('revision', authority.map(r => r[0]), ids)
  same('authority source', authority.map(([id, src]) => [src, id]), claims.map(([id, src]) => [src, id]))
  same('owner', authority.map(([id,,, owner]) => [owner, id]), claims.map(([id,, owner]) => [owner, id]))
  for (const [id,,, trigger, response, fault,, limit] of claims) {
    check(hash([trigger, response, fault, limit].join('\t')) === run.clauses[id], 'stale clause or limit ' + id)
  }
  const cases = rows('cases')
  const selected = cases.flatMap(([group, name,, refs]) =>
    refs === '-' ? [] : refs.split(' ').map(id => [id, group, name]))
  same('selected case', selected, claims.flatMap(([id,,,,,, witness]) => {
    const [group, ...keys] = witness.split(' ')
    return keys.map(key => [id, group, key])
  }))
  const support = table(requirements + 'support.tsv')
  same('context obligation', rows('obligations'), support.flatMap(([ctx, scope,,,, witness]) =>
    [...(/^(API|CLIENT|DEMO|USE)-/.test(scope) ? expand(scope) : [scope]), 'check ' + witness]
      .map(duty => [ctx, duty])))
  const modules = table('ci/liquid/modules.tsv', false)
  const trace = rows('trace')
  same('module assignment', trace.map(r => r.slice(0, 3)), modules)
  same('invocation', [...new Set(modules.map(r => r[0]))], read('ci/liquid/contexts').split('\n')
    .filter(x => x && !x.startsWith('#')).map(x => x.split(/\s/)[0]))
  const behavior = table('ci/liquid/behaviors.tsv')
  same('behavior event', table('ci/liquid/assignments.tsv'), behavior.map(r => r.slice(0, 3)))
  const bindings = table(requirements + 'bindings.tsv').flatMap(([route, mod, group, names]) =>
    names.split(' ').map(name => [route, mod, name, expand(group).map(revision)]))
  same('qualified declaration', rows('qualified'), bindings.flatMap(([route, mod, name, group]) =>
    group.map(id => [route, mod, name, id])))
  const cabal = read(run.name + '.cabal')
  const exposed = cabal.split('\nlibrary\n')[1]?.match(/^  exposed-modules:\n((?:      [^\n]+\n)+)/m)
  check(exposed, 'missing public library')
  same('exposed modules', run.modules, exposed[1].trim().split(/\s+/))
  const routes = []
  const publicNames = []
  for (const [context, mod, entry] of table(evidence + 'exports.tsv', false)) {
    if (context !== 'lib' || !run.modules.includes(mod)) continue
    // No operators in the reviewed surface. Refuse unfamiliar spellings
    // instead of dropping them or inventing a Haddock encoding.
    check(/^[\w.]+(?:\{[\w.]+(?: [\w.]+)*\})?$/.test(entry), 'unsupported public export ' + entry)
    const names = entry.match(/[A-Za-z][\w.]*/g)
    for (const full of new Set(names)) {
      const i = full.lastIndexOf('.')
      publicNames.push([mod, i < 0 ? mod : full.slice(0, i), full.slice(i + 1)])
    }
    names.forEach((full, i) => {
      const name = full.split('.').at(-1)
      const anchor = (i === 0 && /^[A-Z]/.test(name) ? 't:' : 'v:') + name
      routes.push([mod, name, mod.replaceAll('.', '-') + '.html#' + anchor])
    })
  }
  same('GHC public routes', publicNames, bindings.filter(r => r[0] !== 'private').map(r => r.slice(0, 3)))
  const declarations = rows('declarations')
  for (const [ctx, mod, path] of declarations) {
    check(modules.some(([c, m, p]) => c === ctx && m === mod && p === path), 'declaration context ' + path)
  }
  for (const [ctx,, path, membership] of trace) {
    check(run.members.includes(path) === (membership === 'shipped'), 'distribution ' + ctx + ' ' + path)
  }
  checkOwners(run.owners, authority, declarations, support)
  return {claims, ids, bindings, routes, trace, declarations, behavior, support, cases, authority}
}

function snippet(task) {
  const lines = read(task.source).split('\n')
  const matches = lines.flatMap((line, i) => line === task.start ? [i] : [])
  check(matches.length === 1, 'missing or ambiguous example region ' + task.start)
  const region = lines.slice(matches[0], matches[0] + task.count).join('\n')
  check(hash(region) === task.digest, 'example region changed ' + task.source)
  return region
}

// Only the recorded three-step offline path is allowed. Render the same
// edges to text, PlantUML and fixed-coordinate SVG without a font engine.
function diagram(events, pages, kind, title, boundary) {
  const path = 'diagrams/' + kind
  const arrow = kind === 'build' ? ' --> ' : ' -> '
  const lines = events.map(([a, b, label]) => a + ' → ' + b + ' · ' + label)
  const text = lines.join('. ')
  pages[path + '.md'] = '# ' + title + '\n\n' + events.map(([, , , source], i) =>
    (i + 1) + '. ' + lines[i] + ' (' + code(source) + ')').join('\n') +
    '\n\n' + boundary + '\n\n[Return to the task](../user/index.md)'
  pages[path + '.puml'] = "@startuml\n' Generated by " + command +
    '\ntitle ' + title + '\n' + events.map(([a, b, label]) =>
      '"' + a + '"' + arrow + '"' + b + '" : ' + label).join('\n') + '\n@enduml\n'
  pages[path + '.svg'] = [
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 760 242" role="img" aria-labelledby="title description">',
    '<title id="title">' + title + '</title><desc id="description">' + escape(text) + '</desc>',
    '<rect width="760" height="242" fill="#f3f7fa"/>',
    '<g font-family="monospace" font-size="16" fill="#123046">',
    '<text x="24" y="33" font-weight="bold">' + title + '</text>',
    ...events.map(([from, to, label], i) => {
      const y = 52 + i * 60
      return `<g transform="translate(24 ${y})">
<rect width="712" height="48" rx="6" fill="white"/>
<text x="12" y="30">${escape(from)}</text>
<path d="M170 24h48m-8 -7 8 7-8 7" fill="none" stroke="#007367" stroke-width="2"/>
<text x="236" y="30">${escape(to)}</text>
<text x="410" y="30" fill="#006657">${escape(label)}</text></g>`
    }),
    '</g></svg>\n'
  ].join('\n')
}

function render(run, inv, tasks, events) {
  const {claims, ids, bindings, routes, trace, declarations, behavior, support, cases, authority} = inv
  const pages = {}
  const version = run.name + '-' + run.version
  const hackage = 'https://hackage-content.haskell.org/package/' + version
  const link = (id, dir = '') => '[' + id + '](' + dir + id + '.md)'
  const links = (group, dir) => group.map(id => link(id, dir)).join(' · ')
  const taskLink = task => '[' + task.title + '](' + task.slug + '.md)'
  const header = 'Generated in the Git checkout from ' + code('design/requirements/') + ' and ' + code(evidence) +
    ' with ' + code(command) + '. ' + code(version) + '.'
  same('unsupported diagram edge', run.edges, events)
  diagram(events, pages, 'replay', 'Offline replay', run.boundary)
  diagram(run.build, pages, 'build', 'Selected profile dependencies',
    'Source · ' + code(version) + ' profile plan SHA-256 ' + code(run.plan) +
    '. Arrows point from the consumer to a direct dependency. These are build units. They establish no runtime service boundary.')
  pages['user/index.md'] = [
    '# ' + run.question, run.intro,
    ...tasks.map(task => '## ' + taskLink(task) + '\n\n' + task.prompt),
    '## Before replay', run.setup,
    '[Offline sequence](../diagrams/replay.md) · [Declarations and evidence](../developer/index.md)',
    '## Find a decision', ...claims.map(([id,, owner, trigger]) =>
      link(id, '../developer/') + ' · ' + code(owner) + ' · ' + escape(trigger))
  ].join('\n\n')
  for (const task of tasks) {
    check(task.ids.every(id => ids.includes(id)), 'unknown claim in task ' + task.slug)
    const examples = [task.source, ...task.files].filter(p => p.startsWith('examples/'))
    pages['user/' + task.slug + '.md'] = [
      '# ' + task.title, task.prompt, links(task.ids, '../developer/'),
      '## What to expect', task.answer, '## Reproduce from the archive root',
      run.setup, '```sh\n' + task.command + '\n```',
      'From ' + code(task.source) + ' in this archive', '```haskell\n' + snippet(task) + '\n```',
      task.slug === 'history'
        ? '### Recorded result (excerpt)\n\nThe tutorial also prints the “No advertised files” control between success and failure.'
        : '### Recorded result', '```text\n' + task.output.join('\n') + '\n```',
      '## What could change the result?', task.failure,
      'Archive inputs include ' + task.files.map(code).join(', ') + '.',
      ...(examples.length ? [
        '### Example files',
        'Open these paths from the extracted archive root. Online addresses refer to the version shown.',
        ...examples.map(p => '[' + p + '](../../' + p + ') · Online source ' + code(hackage + '/src/' + p))
      ] : []),
      '[All tasks](index.md) · [Owner index](../developer/index.md)'
    ].join('\n\n')
    for (const path of [task.source, ...task.files]) check(run.members.includes(path), 'unshipped input ' + path)
  }

  const model = Object.fromEntries(run.groups.map(([group, guide, bounds]) => [group, code(guide) + ' · ' + bounds]))
  for (const [id, source, owner, trigger, response, fault, witness, limit] of claims) {
    const related = bindings.filter(row => row[3].includes(id))
    const context = run.owners[id]
    const [group] = witness.split(' ')
    check(model[group], 'missing model scope ' + group)
    pages['developer/' + id + '.md'] = [
      '# ' + id + ' · ' + code(owner), escape(trigger) + ', ' + escape(response.replace(/^The /, 'the ')),
      '**Counterexample** · ' + escape(fault), '**Limit** · ' + escape(limit),
      '## Owner and scope', context ? code(context) : 'Caller responsibility outside the library.',
      'Source ' + code(source) + ' · ' + authority.find(r => r[0] === id)[2] + '. ' + run.authority,
      ...(related.length ? ['## Follow the declarations'] : []), ...related.map(([route, mod, name]) =>
        code(route) + ' → ' + code(mod + '.' + name)),
      '## Evidence and limits', 'Selected cases · ' + code(witness), model[group],
      'Model replay and model guide require a checkout · ' + code(run.commands[group]),
      'Hspec runtime suite from the archive or checkout · ' + code('stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124'),
      ...(witness.split(' ').includes('two-clients') ? [
        'For ' + code('two-clients') + ', find “allows two clients to start together on one clock and paces each independently” in ' +
        code('test/ClientSpec.hs') + '. Only Hspec runs this comparison. Both clients start at 0 and 125,000,000 ns.'
      ] : []),
      run.limits,
      '[Evidence index](index.md) · [Reader tasks](../user/index.md)'
    ].join('\n\n')
  }

  const tableLines = (fields, rows) => [fields.join(' | '), fields.map(() => '---').join(' | '),
    ...rows.map(row => row.join(' | '))].join('\n')
  pages['developer/index.md'] = [
    '# Review ' + version, '[Reader tasks](../user/index.md) · [Replay and boundaries](../diagrams/replay.md) · [Build dependencies](../diagrams/build.md)',
    run.authority, run.scope, run.limits,
    'The [manifest](../manifest.json) records input and output digests. Check the [requirements](../../design/requirements/requirements.tsv) against the original decisions before revising them.',
    '## Decisions', links(ids),
    '## Public declarations', 'Each route names the module that exposes the declaration. The next column names its definition. Haddock links are online only. Test these destinations against this build before publication.',
    tableLines(['Route', 'Definition', 'Decisions', 'Haddock'], routes.map(([mod, name, target]) => {
      const [, def,, group] = bindings.find(([via,, word]) => via === mod && word === name)
      return [code(mod), code(def + '.' + name), links(group), '[' + target.split('#')[1] + '](' + hackage + '/docs/' + target + ')']
    })),
    '## Reviewed inputs', 'EARS checkpoint ' + code(run.ears) + '. Earlier offline run ' + code(run.proof) +
      ' on ' + run.date + '. Earlier profile plan SHA-256 ' + code(run.proofPlan) + '. ' + run.tools,
    'The [build diagram](../diagrams/build.md) uses the ' + code(version) + ' profile plan ' + code(run.plan) + '.',
    'These observations describe the stated inputs. Changed archives, new documentation and hosted access need separate checks. A zero constraint count shows activation only.',
    ...run.groups.map(([group]) => '**' + group + '** · ' + model[group]),
    '## Check the evidence in a checkout',
    'Read ' + code('design/requirements/README.md') + ' for source keys and ' + code('ci/liquid/README.md') +
      ' for proof assumptions. Prepare locked tools separately. Pass the clean revision as ' + code('EXPECTED_SHA') + ' before replay.',
    '```sh\n' + run.steps.map(row => row[0]).join('\n') + '\n```',
    '## Declarations and contexts', 'Constraint counts below belong to the earlier offline run at ' + code(run.proof) + '.',
    'The checkout records ' + code('design/evidence/declarations.tsv') + ' and ' + code('design/evidence/cases.tsv') +
      ' list ' + declarations.length + ' declaration records and ' + cases.length +
      ' group and case pairs. The branch ledger has ' + behavior.length + ' events. Check module membership separately in each invocation.',
    tableLines(['Invocation', 'Module', 'Source', 'In archive', 'Constraints'], trace.map(([ctx, mod, path, status,, n]) =>
      [code(ctx), code(mod), code(path), status, n])),
    '## Excluded from proof', ...table('ci/liquid/exclusions.tsv', false).map(row => row.map(code).join(' · ')),
    '## Tools and examples', ...support.map(([ctx, scope,, response, fault, test]) =>
      code(ctx) + ' · ' + scope + '. ' + escape(response) + ' Counterexample · ' + escape(fault) + ' Check · ' + code(test)),
    '## Generator', 'Documentation maintainers own ' + code(driver) +
      ' and ' + code('scripts/check-views.mjs') + '. Both are checkout-only Node programs outside Liquid Haskell. Run the latter to test offline generation, inventory drift, links and refusals. ' +
      'With local history through the EARS checkpoint, add ' + code('--git') + ' to test the committed and staged outputs in a disposable copy.'
  ].join('\n\n')
  for (const path of Object.keys(pages)) {
    if (path.endsWith('.md')) pages[path] = pages[path].trimEnd() + '\n\n---\n\n' + header + '\n'
  }
  return sorted(pages)
}

function tree(root) {
  const paths = []
  function visit(path) {
    for (const entry of fs.readdirSync(path, {withFileTypes: true})) {
      const child = join(path, entry.name)
      const name = relative(root, child)
      if (entry.isDirectory()) {
        paths.push(name + '/')
        visit(child)
      } else {
        check(entry.isFile(), 'wrong output type ' + name)
        paths.push(name)
      }
    }
  }
  check(fs.lstatSync(root).isDirectory(), 'wrong directory type ' + root)
  visit(root)
  return paths.sort()
}
function pathsOf(files) {
  const paths = new Set(files)
  for (const name of files) {
    for (let d = dirname(name); d !== '.'; d = dirname(d)) paths.add(d + '/')
  }
  return [...paths].sort()
}
function write(root, pages) {
  for (const [path, data] of Object.entries(pages)) {
    const target = join(root, path)
    fs.mkdirSync(dirname(target), {recursive: true})
    fs.writeFileSync(target, data, {flag: 'wx'})
  }
}
function compare(root, pages) {
  same('output path', pathsOf(Object.keys(pages)), tree(root))
  for (const [path, data] of Object.entries(pages)) {
    const actual = file(join(root, path))
    if (actual.equals(Buffer.from(data))) continue
    const links = s => [...s.matchAll(/\]\(([^)]+)\)/g)].map(m => m[1])
    const sources = s => [...s.matchAll(/`(https:\/\/hackage-content\.haskell\.org\/package\/[^`]+\/src\/[^`]+)`/g)]
      .map(m => m[1]).join('\n')
    check(sources(data) === sources(actual.toString()), 'stale source address ' + path)
    const linksInOrder = s => links(s).join('\n')
    const expected = linksInOrder(data)
    const observed = linksInOrder(actual.toString())
    const bare = s => s.replace(/#.*/g, '')
    check(bare(expected) === bare(observed), 'wrong version or destination ' + path)
    check(expected === observed, 'wrong anchor ' + path)
    throw new Error('stale output ' + path)
  }
}
function checkLinks(root, names) {
  const files = new Set(names)
  let n = 0
  for (const path of names.filter(p => p.endsWith('.md'))) {
    const md = file(join(root, path)).toString().replace(/```[^]*?```/g, '')
    for (const [, target] of md.matchAll(/\]\(([^)\s]+)\)/g)) {
      if (/^(https?:|mailto:)/.test(target)) continue
      const [part, id] = target.split('#')
      const dest = part ? join(dirname(path), part) : path
      check(files.has(dest), 'broken archive link ' + path + ' → ' + target)
      if (id) {
        const headings = [...file(join(root, dest)).toString().matchAll(/^#+ (.+)$/gm)]
        check(headings.some(([, h]) => h.toLowerCase().replace(/[^\p{L}\d _-]/gu, '').replaceAll(' ', '-') === id),
          'wrong archive anchor ' + path + ' → ' + target)
      }
      n++
    }
  }
  return n
}
// The pinned Haddock emits compact and indented forms. A type follows a
// keyword. Functions, fields and constructors have value anchors, even when
// the constructor and its type have the same spelling.
function checkHaddock(docs, run, routes, members) {
  for (const mod of run.modules) {
    const page = mod.replaceAll('.', '-') + '.html'
    const html = file(join(docs, page)).toString().replace(/<!--[^]*?-->/g, '')
    check(html.match(/<title\s*>([^<]+)<\/title\s*>/)?.[1] === mod, 'wrong Haddock module ' + page)
    const caption = html.match(/<div id="package-header"\s*>\s*<span class="caption"\s*>([^<]+)</)?.[1]
    const version = run.name + '-' + run.version
    if (caption === run.name) {
      // A paired bundle omits the version from the module caption.
      const index = file(join(docs, run.name + '.txt')).toString().split('\n')
      same('Haddock package', ['@package ' + run.name, '@version ' + run.version],
        index.filter(line => /^@(package|version) /.test(line)))
    } else {
      check(caption?.split(':')[0] === version, 'wrong Haddock package ' + page)
    }
    // Haddock treats unescaped slashes as emphasis even in inline code.
    // Read the module description itself, not a path elsewhere on the page.
    const intro = html.match(/<div id="description"\s*>([^]*?)<\/div\s*>/)?.[1]
      ?.replace(/\s+>/g, '>').replace(/\s+/g, ' ')
    function guide(path, role) {
      check(members.includes(path) && intro?.includes('<code>' + path + '</code> for ' + role),
        'wrong Haddock path ' + page + ' expected ' + path + ' for ' + role)
    }
    guide('derived/user/index.md', 'offline tasks')
    guide('derived/developer/index.md', 'declaration owners')
    const ids = [...html.matchAll(/\sid\s*=\s*["']([^"']+)["']/gi)].map(m => m[1])
    const source = /<(?:p|dfn|td) class="src"\s*>\s*(?:<span class="keyword"\s*>(data|newtype|type|class)<\/span\s*>\s*)?<a id="([^"]+)" class="def"\s*>([^<]+)<\/a\s*>/g
    const definitions = new Map()
    for (const [, keyword, id, name] of html.matchAll(source)) {
      definitions.set(id, (keyword ? 't:' : 'v:') + name)
    }
    const expected = routes.filter(([via]) => via === mod).map(([, , route]) => route.split('#')[1])
    for (const anchor of expected) {
      const route = page + '#' + anchor
      const count = ids.filter(id => id === anchor).length
      check(count, 'missing Haddock anchor ' + route)
      check(count === 1, 'duplicate Haddock anchor ' + route)
      check(definitions.get(anchor) === anchor, 'misdirected Haddock anchor ' + route)
    }
    same('Haddock definitions ' + page, expected, [...definitions.keys()])
  }
}
function archive(root, run, pages, routes, docs) {
  const names = [...run.members, ...Object.keys(pages).map(p => 'derived/' + p)]
  same('archive member', pathsOf(names), tree(root))
  compare(join(root, 'derived'), pages)
  for (const path of run.members) {
    check(hash(file(join(root, path))) === inputs[path], 'archive bytes ' + path)
  }
  const links = checkLinks(root, names)
  if (docs) checkHaddock(docs, run, routes, names)
  console.log('Verified', names.length, 'archive files,', links, 'local links,',
    docs ? routes.length + ' rendered anchors' : 'rendered anchors unchecked')
}
// Independent of the editable receipt and its file checksum. Update these
// expectations only after comparing the ordered commands with the original
// successful logs and reviewing the plan, archive, input and claim changes.
function checkReplay(run) {
  const commands = [
    'ci/check-liquid --prepare',
    './ci/check-pacing',
    './ci/check-pacing --transport',
    './ci/check-pacing --retrieval',
    'ci/check-liquid',
    'runghc ci/Verify.hs',
    'bash ci/package-docs check-published-fixtures'
  ]
  const models = {
    'pacing': './ci/check-pacing',
    'transport': './ci/check-pacing --transport',
    'retrieval': './ci/check-pacing --retrieval'
  }
  check(Array.isArray(run.steps) && run.steps.every(row =>
    Array.isArray(row) && row.length === 2 && typeof row[0] === 'string' &&
    typeof row[1] === 'string' && /^[a-f0-9]{64}$/.test(row[1])), 'incomplete replay receipt')
  const actual = run.steps.map(([cmd]) => cmd)
  same('replay command', commands, actual)
  check(commands.every((cmd, i) => cmd === actual[i]), 'replay order differs')
  check(hash(JSON.stringify(run.steps)) ===
    '04dc0d5dcf13dc6750397625554ea48c3e3b1e9e9e91ecaecd336bb0589a9067', 'replay log differs')
  same('model command', Object.entries(models), Object.entries(run.commands))
  same('model group', Object.keys(models), run.groups.map(([group]) => group))
  checkBuild(run.build)
  // Pin the reviewed inventories and all remaining metadata, including the
  // review window, authority and task guidance. Each digest covers the UTF-8
  // JSON.stringify result in receipt order. New fields require review too.
  const {steps, commands: replay, owners, build, members, inputs, edges, ...claims} = run
  check(hash(JSON.stringify(members)) ===
    '604ee28f323c100b08cc8f882c359040f9123590cb9d67695cd128d5c656f8fb', 'reviewed archive members differ')
  check(hash(JSON.stringify(inputs)) ===
    'fdb8ec13ed6bc77694dd885857b8dea6c4ad31902f5b507488e42e9bc9581320', 'reviewed input inventory differs')
  check(hash(JSON.stringify(edges)) ===
    '1babf7bc5ce7948a85d612d0f2334ba0fd95b9315f38de0fc6adaaa0f2633c22', 'reviewed replay edges differ')
  check(hash(JSON.stringify(claims)) ===
    '2f26773b391063ba65a1294bd1c72d612279d612df0394948a33ffc59ad5f6f7', 'reviewed receipt claims differ')
}

async function generate() {
  const [offline, mode, root, docs, ...extra] = process.argv.slice(2)
  check(offline === '--offline' && !extra.length && (
    (mode === '--check' && !root) || (mode === '--write' && !docs) || (mode === '--archive' && root)),
    'use --offline --check | --write [empty-directory] | --archive extracted-root [haddock-root]')
  const record = read(evidence + 'receipt.json')
  check(hash(record) === read(evidence + 'receipt.sha256').trim(), 'changed review receipt')
  const run = JSON.parse(record)
  check(process.version === run.node && hash(file(process.execPath)) === run.nodeSHA256, 'Node tool pin')
  check(run.date <= run.asOf && run.asOf <= run.reviewBy, 'expired evidence at review date')
  checkReplay(run)
  const inv = inventory(run)
  const tasks = JSON.parse(read(evidence + 'tasks.json'))
  const events = rows('events')
  const pages = render(run, inv, tasks, events)
  // Pin independently reviewed sources, never yesterday's rendered prose.
  for (const [path, digest] of Object.entries(run.inputs)) {
    read(path)
    check(inputs[path] === digest, 'stale evidence input ' + path)
  }
  read(driver)
  read('scripts/check-views.mjs')
  same('declared inputs', [...Object.keys(run.inputs), evidence + 'receipt.json', evidence + 'receipt.sha256', driver, 'scripts/check-views.mjs'], Object.keys(inputs))
  check(run.members.every(p => p in inputs), 'unrecorded distribution member')
  check(read('package.yaml').startsWith('name: ' + run.name + '\nversion: ' + run.version + '\n'), 'wrong package version')
  pages['manifest.json'] = json({
    generator: command, package: run.name, version: run.version, asOf: run.asOf,
    runtime: {node: run.node, sha256: run.nodeSHA256, renderer: driver, locale: 'UTF-8', dates: 'UTC'},
    claims: inv.ids.slice().sort(), destinations: inv.routes.map(row => row[2]).sort(),
    inputs: sorted(inputs), outputs: sorted(Object.fromEntries(Object.entries(pages).map(([k, v]) => [k, hash(v)])))
  })
  if (mode === '--archive') return archive(root, run, pages, inv.routes, docs)
  if (mode === '--write' && root) {
    check(tree(root).length === 0, 'output must be empty')
    write(root, pages)
    return
  }
  const tmp = fs.mkdtempSync(join(tmpdir(), 'edgar-views-'))
  try {
    write(tmp, pages)
    compare(tmp, pages)
    if (mode === '--write') {
      // Refuse to overwrite non-files, obsolete files or unexpected directories.
      if (fs.existsSync('derived')) {
        const allowed = pathsOf(Object.keys(pages))
        for (const p of tree('derived')) check(allowed.includes(p), 'unexpected output ' + p)
      }
      fs.mkdirSync('derived', {recursive: true})
      for (const path of Object.keys(pages)) {
        const target = join('derived', path)
        fs.mkdirSync(dirname(target), {recursive: true})
        if (fs.existsSync(target)) check(fs.lstatSync(target).nlink === 1, 'linked output ' + path)
        fs.copyFileSync(join(tmp, path), target)
      }
    }
    compare('derived', pages)
    if (mode === '--check' && fs.existsSync('.git')) {
      const git = async (...args) => (await promisify(execFile)('git', args)).stdout.trimEnd()
      const versioned = await git('ls-tree', '-r', '--name-only', 'HEAD', '--', 'derived')
      same('committed output', Object.keys(pages).map(p => 'derived/' + p), versioned.split('\n').filter(Boolean))
      check(!await git('diff', '--cached', '--name-only', 'HEAD', '--', 'derived'), 'staged output differs')
      check(!await git('diff', '--name-only', 'HEAD', '--', 'derived'), 'committed output differs')
      const paths = (await git('ls-files', '--cached', '--others', '--exclude-standard')).split('\n')
      const programs = list => list.filter(path => /\.(hs|mjs|sh|c)$/.test(path) || path.startsWith('.github/workflows/'))
      same('program inventory', programs(Object.keys(inputs)), programs(paths))
    }
    checkLinks('.', [...run.members, ...Object.keys(pages).map(p => 'derived/' + p)])
    console.log(run.name, mode, inv.ids.length, 'claims,', inv.routes.length, 'anchors,',
      inv.cases.length, 'case pairs,', Object.keys(pages).length, 'outputs')
  } finally {
    fs.rmSync(tmp, {recursive: true, force: true})
  }
}
try {
  await generate()
} catch (error) {
  fs.writeSync(2, 'Views: ' + error.message + '\n')
  process.exitCode = 1
}
