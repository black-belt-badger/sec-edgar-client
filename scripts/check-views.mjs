// Exercise the real CLI in a clean, Git-free copy. Never edit the reviewed tree.
import * as fs from 'node:fs'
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
} finally {
  fs.rmSync(root, {recursive: true, force: true})
}
