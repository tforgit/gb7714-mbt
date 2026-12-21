import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtempSync, readFileSync, writeFileSync, rmSync, linkSync, symlinkSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'

const cli = resolve(process.argv[2] || '_build/js/release/build/cmd/gb7714/gb7714.js')
const tmp = mkdtempSync(join(tmpdir(), 'gb7714-check-'))
const read = file => readFileSync(file, 'utf8')
let checks = 0
function run(args, code = 0, input = '') {
  const result = spawnSync(process.execPath, [cli, ...args], {input, encoding:'utf8', timeout:15000})
  if (result.error) throw result.error
  assert.equal(result.status, code, args.join(' ') + '\n' + result.stderr)
  if (code) {
    assert.equal(result.stdout, '')
    assert.ok(result.stderr.length)
    assert.doesNotMatch(result.stderr, /at .*\.js:\d+:/)
  }
  checks++
  return result
}

try {
  const bib = 'examples/mixed.bib'
  const csl = 'examples/mixed.json'
  const issues = 'examples/issues.bib'
  assert.equal(run(['examples/conference.bib','--strict']).stdout,read('examples/conference.txt'))
  for (const ext of ['bib','json']) {
    assert.equal(run(['examples/chapters.'+ext,'--strict']).stdout,read('examples/chapters.txt'))
    assert.equal(run(['examples/chapters.'+ext,'--style','author-year','--strict']).stdout,read('examples/chapters-author-year.txt'))
  }
  const dest = join(tmp,'文献 output.md')
  for (const style of ['numeric','author-year']) {
    const expected = read('examples/'+style+'.txt')
    for (const ext of ['bib','json']) {
      const result = run(['examples/verified.'+ext,'--strict','--style',style])
      assert.equal(result.stderr,'')
      assert.equal(result.stdout,read('examples/verified-'+style+'.txt'))
    }
    assert.equal(expected.trimEnd().split('\n').length,16)
    for (const file of [bib,csl]) {
      const result = run([file,'--style',style,'--strict'])
      assert.equal(result.stdout, expected)
      assert.equal(result.stderr, '')
    }
    const md = run([bib,'--style',style,'--format','markdown']).stdout
    assert.equal(md.split('\n').filter(s=>s.startsWith('- ')).length,16)
    assert.ok(md.includes('\\[J\\]'))
    assert.equal(run([csl,'--style',style,'--format','markdown','-o',dest]).stdout,'')
    assert.equal(read(dest),md)
  }
  assert.equal(run(['-','--input','bibtex'],0,read(bib)).stdout,read('examples/numeric.txt'))
  assert.equal(run(['-','--input','csl'],0,'\ufeff'+read(csl)).stdout,read('examples/numeric.txt'))
  assert.match(run(['-h']).stdout,/--style/)
  assert.match(run(['--version']).stdout,/0\.2\.0/)
  for (const args of [[],['-'],['-','-','--input','bibtex'],['--unknown'],[bib,'--style','foo'],[bib,'--format','xml'],[bib,'--output'],[bib,'--report','--report-json']]) {
    assert.match(run(args,2).stderr,/--help/)
  }
  assert.equal(run([issues]).stderr,'')
  assert.match(run([issues,'--report']).stderr,/line 2 .*duplicate-key/)
  const warnings = JSON.parse(run([issues,'--report-json']).stderr)
  assert.equal(warnings.length,9)
  for (const code of ['missing','duplicate-title-year','duplicate-key','duplicate-doi','unknown-type']) {
    assert.ok(warnings.some(w=>w.code===code))
  }
  const checked = run([bib,'--check','--report-json'])
  assert.equal(checked.stdout,'')
  assert.deepEqual(JSON.parse(checked.stderr),[])
  assert.deepEqual(JSON.parse(run([issues,'--check','--report-json'],3).stderr),warnings)
  run([bib,'--check','-o',dest],2)
  run([bib,'--output',dest,'-o','-'],2)
  const missing = join(tmp,'missing.json')
  const ioRead = JSON.parse(run([missing,'--report-json'],1).stderr)
  assert.equal(ioRead[0].code,'io')
  assert.equal(ioRead[0].source,missing)
  const ioWrite = JSON.parse(run([issues,'-o',tmp,'--report-json'],1).stderr)
  assert.deepEqual(ioWrite.slice(0,-1),warnings)
  assert.equal(ioWrite.at(-1).code,'io')
  const badJson = JSON.parse(run(['-','--input','csl','--report-json'],1,'[{').stderr)
  assert.equal(badJson[0].code,'syntax')
  writeFileSync(dest,'keep')
  run([issues,'--strict','-o',dest],3)
  assert.equal(read(dest),'keep')
  const bad = '@book{k,\n title = ,}\n@book{y,title={valid}}'
  assert.match(run(['--input','bibtex','-','-o',dest],1,bad).stderr,/line 2/)
  assert.equal(read(dest),'keep')
  run(['--input','csl','-'],1,'[')
  run(['--input','bibtex','-'],1,Buffer.from([255]))
  run([join(tmp,'absent.json')],1)
  run([bib,'-o',tmp],1)
  const source = join(tmp,'copy.bib')
  const hard = join(tmp,'hardlink')
  const soft = join(tmp,'symlink')
  writeFileSync(source,read(bib))
  linkSync(source,hard)
  symlinkSync(source,soft)
  for (const target of [source,hard,soft]) run([source,'-o',target],1)
  assert.equal(read(source),read(bib))
  const paired = run(['examples/verified.bib','examples/verified.json','--check','--report-json'],3)
  const merged = JSON.parse(paired.stderr)
  assert.equal(merged.length,6)
  for (const d of merged) {
    assert.match(d.source,/^examples\/verified\.json:item [12]$/)
    assert.match(d.message,/examples\/verified\.bib:line/)
  }
  const chapterText = read('examples/chapters.txt').replace('[1]','[3]').replace('[2]','[4]')
  const expectedMerged = read('examples/verified-numeric.txt') + chapterText
  assert.equal(run(['examples/verified.json','examples/chapters.bib','--strict']).stdout,expectedMerged)
  assert.equal(run(['-','examples/chapters.bib','--input','csl','--strict'],0,read('examples/verified.json')).stdout,expectedMerged)
  assert.equal(run(['examples/verified.bib','examples/chapters.json','--strict','-o',dest]).stdout,'')
  assert.equal(read(dest),expectedMerged)
  const broken = join(tmp,'damaged.json')
  writeFileSync(broken,'[')
  const parseFailure = run([bib,broken,'--report-json','-o',dest],1)
  assert.equal(JSON.parse(parseFailure.stderr)[0].source,broken+':JSON')
  assert.equal(read(dest),expectedMerged)
  const readFailure = run([bib,missing,'--report-json','-o',dest],1)
  assert.equal(JSON.parse(readFailure.stderr)[0].source,missing)
  assert.equal(read(dest),expectedMerged)
  for (const target of [source,hard]) run(['examples/verified.json',source,'-o',target],1)
  assert.equal(read(source),read(bib))
  console.log('CLI OK · '+checks+' runs · 20 paired references, including chapters × 2 formats of input × 2 styles')
} finally {
  rmSync(tmp,{recursive:true,force:true})
}
