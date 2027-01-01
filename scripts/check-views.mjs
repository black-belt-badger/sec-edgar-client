// Exercise the real CLI in a clean, Git-free copy. Never edit the reviewed tree.
import * as fs from 'node:fs'
import { createHash } from 'node:crypto'
import { join, dirname } from 'node:path'
import { tmpdir } from 'node:os'
import { promisify } from 'node:util'
import { execFile } from 'node:child_process'
import assert from 'node:assert/strict'

const root = fs.mkdtempSync(join(tmpdir(), 'views-controls-'))
const work = join(root, 'work')
const receipt = 'design/evidence/receipt.json'
const run = JSON.parse(fs.readFileSync(receipt))
const derive = 'scripts/derive.mjs'
const claims = 'design/requirements/requirements.tsv'
const bindings = 'design/requirements/bindings.tsv'
const support = 'design/requirements/support.tsv'
const modules = 'ci/liquid/modules.tsv'
const at = p => join(work, p)
const read = p => fs.readFileSync(at(p), 'utf8')

const runFile = promisify(execFile)
async function invoke(args, refusal) {
  try {
    await runFile(process.execPath, [derive, '--offline', ...args], {cwd: work})
    assert.ok(!refusal, 'unexpected pass for ' + refusal)
  } catch (error) {
    if (!refusal || error.code !== 1) throw error
    assert.ok(error.stderr.includes(refusal), error.stderr)
    console.log('Refused', error.stderr.trim().slice(7))
  }
}
async function fault(path, label, change) {
  const old = read(path)
  const replacement = change(old)
  assert.notEqual(old, replacement, label)
  if (replacement === null) fs.unlinkSync(at(path))
  else fs.writeFileSync(at(path), replacement)
  await invoke(['--check'], label)
  if (replacement !== null) assert.equal(read(path), replacement)
  else assert.ok(!fs.existsSync(at(path)))
  fs.writeFileSync(at(path), old)
}
// Reseal each edited input so that a checksum failure cannot hide a bad ledger.
async function replayFault(label, change) {
  const seal = 'design/evidence/receipt.sha256'
  const saved = read(receipt)
  const checksum = read(seal)
  const edited = JSON.parse(saved)
  change(edited)
  const bytes = JSON.stringify(edited)
  fs.writeFileSync(at(receipt), bytes)
  fs.writeFileSync(at(seal), createHash('sha256').update(bytes).digest('hex') + '\n')
  for (const mode of ['--write', '--check']) {
    console.log('Testing', mode, label)
    await invoke([mode], label)
  }
  fs.writeFileSync(at(receipt), saved)
  fs.writeFileSync(at(seal), checksum)
}

async function renderedAnchors() {
  const archive = join(root, 'archive')
  const docs = join(root, 'docs')
  const args = ['--archive', archive, docs]
  fs.mkdirSync(docs)
  fs.cpSync(at('derived'), join(archive, 'derived'), {recursive: true})
  for (const p of run.members) {
    fs.mkdirSync(dirname(join(archive, p)), {recursive: true})
    fs.copyFileSync(at(p), join(archive, p))
  }
  for (const target of JSON.parse(read('derived/manifest.json')).destinations) {
    const [page, id] = target.split('#')
    const prefix = id.startsWith('t:') ? '<span class="keyword">data</span> ' : ''
    const path = join(docs, page)
    if (!fs.existsSync(path)) {
      const mod = page.slice(0, -5).replaceAll('-', '.')
      fs.writeFileSync(path, '<title>' + mod + '</title><div id="package-header"><span class="caption">' +
        run.name + '-' + run.version + '</span></div>')
    }
    fs.appendFileSync(path,
      '<p class="src">' + prefix + '<a id="' + id + '" class="def">' + id.slice(2) + '</a></p>\n')
  }
  await invoke(args)
  const [left, right] = ['completeUrl', 'completeBytes']
  const path = join(docs, 'SEC-Edgar-Client.html')
  const saved = fs.readFileSync(path, 'utf8')
  const a = 'id="v:' + left + '"'
  const b = 'id="v:' + right + '"'
  assert.ok(saved.includes(a) && saved.includes(b))
  fs.writeFileSync(path, saved.replace(a, 'SWAP').replace(b, a).replace('SWAP', b))
  await invoke(args, 'misdirected Haddock anchor')
  fs.writeFileSync(path, saved.replace(a, ''))
  await invoke(args, 'missing Haddock anchor')
  fs.writeFileSync(path, saved + '<span ' + a + '></span>')
  await invoke(args, 'duplicate Haddock anchor')
  fs.writeFileSync(path, saved)
  await invoke(args)
}
function swap(column, first, second) {
  return text => {
    const rows = text.split('\n').map(s => s.split('\t'))
    const a = rows[first]
    const b = rows[second]
    const value = a[column]
    a[column] = b[column]
    b[column] = value
    return rows.map(r => r.join('\t')).join('\n')
  }
}
try {
  for (const p of [...Object.keys(run.inputs), receipt, 'design/evidence/receipt.sha256', derive, 'scripts/check-views.mjs']) {
    fs.mkdirSync(dirname(at(p)), {recursive: true})
    fs.copyFileSync(p, at(p))
  }
  fs.cpSync('derived', at('derived'), {recursive: true})
  await invoke(['--check'])
  for (const target of ['first', 'second-root']) {
    const dest = join(root, target)
    fs.mkdirSync(dest)
    await invoke(['--write', dest])
    await runFile('diff', ['-r', '--no-dereference', at('derived'), dest])
  }
  const task = JSON.parse(read('design/evidence/tasks.json'))[0]
  await fault(receipt, 'missing or wrong type ' + receipt, () => null)
  await fault(receipt, 'changed review receipt', s => s.replace(run.plan, 'stale'))
  const verify = run.steps.findIndex(([cmd]) => cmd === 'runghc ci/Verify.hs')
  assert.ok(verify > 0)
  await replayFault('replay command missing', r => r.steps.splice(verify, 1))
  await replayFault('unexpected "ci/check-liquid --prepare"', r => { r.steps[verify] = r.steps[0] })
  await replayFault('replay order differs', r => r.steps.reverse())
  await replayFault('replay log differs', r => { r.steps[verify][1] = r.steps[0][1] })
  await replayFault('model command missing', r => {
    const [a, b] = Object.keys(r.commands)
    r.commands[a] = r.commands[b]
  })
  await replayFault('reviewed receipt claims differ', r => { r.scope += ' Extra success.' })
  for (const id of ['USE-01', 'CLIENT-02.r1']) {
    const page = read('derived/developer/' + id + '.md')
    assert.ok(page.includes('test/ClientSpec.hs') && page.includes('allows two clients'))
    assert.ok(page.includes('Hspec runtime suite') && page.includes('test --test-arguments=--seed=9124'))
  }
  assert.ok(read('derived/user/history.md').includes('Recorded result (excerpt)'))
  await renderedAnchors()
  await fault(claims, 'owner missing', swap(2, 1, 2))
  await fault(claims, 'authority source missing', swap(1, ...run.controls.sources))
  await fault(claims, 'revision missing', s => s.replace('.r1', '.r0'))
  await fault(claims, 'stale clause', swap(4, 1, 2))
  await fault(claims, 'selected case missing', swap(6, 1, 2))
  await fault(support, 'context obligation missing', swap(5, ...run.controls.contexts))
  const [a, b] = run.controls.names
  await fault(bindings, 'qualified declaration missing', s => s.replace(a, 'SWAP').replace(b, a).replace('SWAP', b))
  await fault(bindings, 'qualified declaration missing', s => s.replace(a, ''))
  await fault(modules, 'module assignment missing', s => {
    const lines = s.trimEnd().split('\n')
    const i = lines.findIndex(line => line.startsWith(run.controls.module + '\t'))
    assert.ok(i >= 0)
    lines[i] = lines.find(line => line.startsWith('test:spec\t'))
    return lines.join('\n') + '\n'
  })
  await fault(task.source, 'example region', s => s.replace(task.start, 'removed'))
  await fault(task.files[0], 'stale evidence input', s => s + ' ')
  const history = JSON.parse(read('design/evidence/tasks.json')).find(t => t.slug === 'history')
  await fault(history.files[0], 'missing or wrong type ' + history.files[0], () => null)
  const guide = 'derived/user/history.md'
  await fault(guide, 'stale source address ' + guide.slice(8),
    s => s.replace('/package/' + run.name + '-' + run.version + '/src/', '/package/' + run.name + '-0.1.1.0/src/'))
  await fault(guide, 'wrong version or destination ' + guide.slice(8),
    s => s.replace('](../../examples/', '](../../missing/'))
  const events = 'design/evidence/events.tsv'
  await fault(events, 'missing or wrong type ' + events, () => null)
  await fault(events, 'unsupported diagram edge', s => s + 'Reader\tLive SEC\tGET\tunknown\n')
  const index = 'derived/developer/index.md'
  await fault(index, 'wrong version', s => s.replace('/package/' + run.name + '-' + run.version, '/package/' + run.name + '-0.1.0.0'))
  await fault(index, 'wrong anchor', s => s.replace(/#v:\w+/, '#v:other'))
  await fault(index, 'wrong anchor', s => {
    const [a, b] = [...new Set(s.match(/#v:\w+/g))]
    assert.ok(a && b)
    return s.replace(a, 'SWAP').replace(b, a).replace('SWAP', b)
  })
  await fault('derived/diagrams/replay.svg', 'stale output', s => s + '\n')
  await fault('derived/user/index.md', 'output path missing', () => null)
  await fault('derived/developer/' + task.ids[0] + '.md', 'stale output', s => s.replace('shall', 'may'))
  const extra = at('derived/obsolete')
  fs.writeFileSync(extra, '')
  await invoke(['--check'], 'output path unexpected')
  fs.unlinkSync(extra)
  fs.symlinkSync('absent', extra)
  await invoke(['--check'], 'wrong output type')
  fs.unlinkSync(extra)
  await invoke(['--check'])
  console.log('Two empty roots and intact neighbors passed')
  // Optional because a source export or a shallow checkout can lack the
  // EARS commit. Only the disposable index and detached HEAD are changed.
  if (process.argv[2] === '--git') {
    const repo = join(root, 'history')
    await runFile('git', ['clone', '--local', '--shared', '--no-checkout', process.cwd(), repo])
    fs.renameSync(join(repo, '.git'), at('.git'))
    const git = (...args) => runFile('git', args, {cwd: work})
    const head = (await git('rev-parse', 'HEAD')).stdout.trim()
    await git('update-ref', '--no-deref', 'HEAD', run.ears)
    await git('read-tree', run.ears)
    await invoke(['--check'], 'committed output missing')
    await git('add', '--', 'derived')
    await invoke(['--check'], 'committed output missing')
    await git('update-ref', '--no-deref', 'HEAD', head)
    await git('read-tree', head)
    const page = 'derived/user/index.md'
    const original = read(page)
    fs.writeFileSync(at(page), 'stale')
    await git('add', '--', page)
    fs.writeFileSync(at(page), original)
    await invoke(['--check'], 'staged output differs')
    await git('read-tree', head)
    await invoke(['--check'])
    console.log('Committed outputs passed')
  }
} finally {
  fs.rmSync(root, {recursive: true, force: true})
}
