import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, readFileSync, writeFileSync, rmSync, linkSync, symlinkSync } from 'node:fs'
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
  assert.match(run(['--version']).stdout,/0\.5\.0/)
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
  for (const target of [source,hard]) run([source,'-o',target],1)
  // A standard Windows account may lack permission to create file symlinks.
  // A directory junction still exercises the non-regular destination guard.
  try {
    symlinkSync(source,soft)
  } catch (err) {
    if (process.platform !== 'win32' || err.code !== 'EPERM') throw err
    symlinkSync(resolve('examples'),soft,'junction')
    console.log('Windows EPERM · junction checked instead of file symlink')
  }
  run([source,'-o',soft],1)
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
  const books = ['examples/conference.bib','examples/chapters.json']
  const manifest = 'examples/order.txt'
  const ordered = read('examples/ordered.txt')
  assert.equal(run([...books,'--order',manifest,'--strict']).stdout,ordered)
  assert.equal(run([...books,'--order','-','--strict'],0,'\ufeff'+read(manifest).replaceAll('\n','\r\n')).stdout,ordered)
  const audit = run([...books,'--check','--report-json','--order',manifest])
  assert.equal(audit.stdout,'')
  assert.deepEqual(JSON.parse(audit.stderr),[])
  const badOrder = run([bib,'--order','-','--report-json','-o',dest],1,'demo1\n\nmissing\nmissing')
  const failures = JSON.parse(badOrder.stderr)
  assert.equal(failures.length,1)
  assert.equal(failures[0].source,'-:line 3')
  assert.equal(failures[0].code,'order-unknown')
  assert.equal(read(dest),expectedMerged)
  const conflict = run(['examples/verified.bib','examples/verified.json','--order','-','--report-json'],1,'turing1950')
  const collision = JSON.parse(conflict.stderr)[0]
  assert.equal(collision.code,'order-ambiguous')
  assert.match(collision.message,/verified\.bib:line 2.*verified\.json:item 1/)
  assert.match(run([bib,'--order','-'],1,'\r\n \n').stderr,/order-empty/)
  assert.equal(JSON.parse(run([bib,'--order',missing,'--report-json'],1).stderr)[0].source,missing)
  run([bib,'--order',manifest,'--order','-'],2)
  run(['-','--input','bibtex','--order','-'],2)
  const orderFile = join(tmp,'引用顺序.txt')
  const orderAlias = join(tmp,'order-alias')
  writeFileSync(orderFile,'demo1\n')
  linkSync(orderFile,orderAlias)
  for (const target of [orderFile,orderAlias]) run([bib,'--order',orderFile,'-o',target],1)
  assert.equal(read(orderFile),'demo1\n')
  const damaged = run([bib,broken,'--order',orderFile,'--report-json','-o',dest],1)
  assert.equal(JSON.parse(damaged.stderr)[0].source,broken+':JSON')
  assert.equal(read(dest),expectedMerged)
  assert.equal(run(['-','--input','bibtex','--order',orderFile,'--strict'],0,read(bib)).stdout,read('examples/numeric.txt').split('\n')[0]+'\n')
  writeFileSync(orderFile,'demo1\n???\n')
  assert.equal(JSON.parse(run([bib,'--order',orderFile,'--report-json'],1).stderr)[0].source,orderFile+':line 2')
  const fromParent = read('examples/conference.bib').replace('{Data Forum}','missingMacro')
  const inherited = run(['-','--input','bibtex','examples/chapters.json','--order',manifest,'--strict','--report-json','-o',dest],3,fromParent)
  assert.equal(JSON.parse(inherited.stderr)[0].code,'undefined-macro')
  assert.equal(read(dest),expectedMerged)
  assert.match(run(['--help']).stdout,/--standard 2015\|2025/)
  for (const args of [['--standard'],['--standard','2024'],['--standard','2015','--standard','2025']]) {
    run([bib,...args],2)
  }
  for (const [file,style] of [[bib,'numeric'],[csl,'author-year']]) {
    assert.equal(run([file,'--standard','2015','--style',style,'--strict']).stdout,read('examples/'+style+'.txt'))
  }
  const std = '@standard{s,number={TEST 42},title={Offline exchange}}'
  assert.equal(run(['-','--input','bibtex','--standard','2025','--strict'],0,std).stdout,'[1] TEST 42 Offline exchange[S].\n')
  run(['-','--input','bibtex','--standard','2015','--strict'],3,std)
  const journal = '{"type":"article-journal","id":"a","title":"Review","URL":"https://example.org","issued":{"date-parts":[[2025,2,27]]},"container-title":"News","author":[{"family":"Doe","given":"Jane"}]}'
  assert.equal(run(['-','--input','csl','--standard','2025','--strict'],0,journal).stdout,'[1] Doe J. Review[J/OL]. News, 2025-02-27. https://example.org.\n')
  const badVisits = run(['-','--standard','2025','--input','bibtex','--strict','--report-json','-o',dest],3,'@online{w,title={Site},url={https://example.org/}}')
  assert.equal(JSON.parse(badVisits.stderr)[0].message,'缺少 accessed')
  assert.equal(read(dest),expectedMerged)
  const current = run([...books,'--standard','2025','--order',manifest,'--strict'])
  assert.equal(current.stdout,ordered.replace('RAY J','Ray J').replace('FOX C','Fox C').replace('FOX A','Fox A').replace('LEE S','Lee S').replace('[2025-01-08]',''))
  for (const style of ['numeric','author-year']) {
    const expected = read('examples/gb2025-'+style+'.txt')
    assert.equal(expected.trimEnd().split('\n').length,12)
    const outputs = []
    for (const ext of ['bib','json']) {
      const args = ['examples/gb2025.'+ext,'--standard','2025','--style',style,'--strict']
      const result = run(args)
      assert.equal(result.stdout,expected)
      assert.equal(result.stderr,'')
      const md = run([...args,'--format','markdown']).stdout
      assert.ok(md.includes('\\[DS/OL\\]') && md.includes('\\[PP/OL\\]'))
      outputs.push(md)
    }
    assert.equal(outputs[0],outputs[1])
  }
  // Two old reports carry a year but no release day. Do not fabricate one.
  for (const file of [bib,csl]) {
    const migration = JSON.parse(run([file,'--standard','2025','--check','--report-json'],3).stderr)
    assert.deepEqual(migration.map(d => [d.key,d.code]),[['demo15','incomplete-date'],['demo16','incomplete-date']])
    assert.match(migration[0].source,file===bib ? /^line [0-9]+$/ : /^item 15$/)
  }
  const pair = ['examples/gb2025.bib','examples/gb2025.json']
  const checked25 = run([pair[1],'--standard','2025','--check','--report-json'])
  assert.deepEqual(JSON.parse(checked25.stderr),[])
  assert.equal(checked25.stdout,'')
  const collision25 = run([...pair,'--standard','2025','--order','-','--report-json','-o',dest],1,'data')
  assert.equal(JSON.parse(collision25.stderr)[0].code,'order-ambiguous')
  assert.equal(read(dest),expectedMerged)
  const legacy25 = JSON.parse(run([pair[0],'--standard','2015','--check','--report-json'],3).stderr)
  assert.ok(legacy25.some(d=>d.key==='data' && d.code==='unknown-type'))
  const invalid25 = run(['--input','csl','-','--standard','2025','--check','--report-json'],3,'{"id":"p","type":"preprint","title":"A","accessed":{"date-parts":[[2025,2,29]]}}')
  assert.deepEqual(JSON.parse(invalid25.stderr).map(d=>d.code),['missing','invalid-date'])
  const ordered25 = run([pair[1],'--standard','2025','--strict','--order','-','-o',dest],0,'pp\ndata\npp')
  assert.equal(ordered25.stdout,'')
  const rows25 = read('examples/gb2025-numeric.txt').split('\n')
  assert.equal(read(dest),rows25[2].replace('[3]','[1]')+'\n'+rows25[1]+'\n')
  const unchanged = read(dest)
  for (const [input,status,code] of [
    ['{"type":"book","id":"x","title":"X","DOI":"10.5/a","doi":"10.5/b"}',1,'invalid-record'],
    ['{"type":"book","id":"x","title":"X","issued":{"dates":[[2000]]}}',3,'invalid-date'],
    ['{"type":"book","id":"x","title":"X","DOI":"https://doi.org/10.5555/a%0Ab"}',3,'invalid-doi']
  ]) {
    const bad = run(['-','--input','csl','--standard','2025','--strict','--report-json','-o',dest],status,input)
    assert.equal(JSON.parse(bad.stderr)[0].code,code)
    assert.equal(read(dest),unchanged)
  }
  const repeated = run(['examples/verified.json','-','--input','bibtex','--standard','2025','--check','--report-json'],3,
    '@book{other,title={A},url={https://doi.org/10.1093%2Fmind%2FLIX.236.433}}')
  const duplicate = JSON.parse(repeated.stderr)
  assert.equal(duplicate.length,1)
  assert.equal(duplicate[0].code,'duplicate-doi')
  assert.match(duplicate[0].message,/verified\.json:item 1/)
  for (const style of ['numeric','author-year']) {
    const files = [bib,'examples/verified.json','--style',style]
    const diff = JSON.parse(run([...files,'--compare','--format','json']).stdout)
    const before = run([...files,'--standard','2015']).stdout.trimEnd().split('\n')
    const after = run([...files,'--standard','2025']).stdout.trimEnd().split('\n')
    assert.equal(diff.total,18)
    assert.equal(diff.diagnostics_2015.length,0)
    assert.deepEqual(diff.diagnostics_2025.map(d=>d.key),['demo15','demo16'])
    for (const d of diff.differences) {
      assert.equal(before[d.position_2015-1],d.text_2015)
      assert.equal(after[d.position_2025-1],d.text_2025)
    }
    assert.equal(diff.changed,diff.differences.filter(d=>d.text_2015!==d.text_2025).length)
    assert.equal(diff.moved,diff.differences.filter(d=>d.position_2015!==d.position_2025).length)
  }
  const textDiff = run(['examples/verified.bib','--compare'])
  assert.match(textDiff.stdout,/共 2 条，文字变化 1 条/)
  assert.match(textDiff.stdout,/turing1950/)
  const filteredDiff = run(['-','--input','bibtex','--compare','--format','markdown','--order',manifest,'examples/chapters.json'],0,read(books[0]))
  assert.match(filteredDiff.stdout,/## river/)
  assert.match(filteredDiff.stdout,/共 3 条/)
  for (const flags of [['--standard','2015'],['--strict'],['--report-json'],['--check']]) run([bib,'--compare',...flags],2)
  run([bib,'--format','json'],2)
  run([source,'--compare','-o',hard],1)
  assert.equal(read(source),read(bib))
  const noComparison = run([broken,'--compare','--format','json','-o',dest],1)
  assert.equal(JSON.parse(noComparison.stderr).diagnostics_2025[0].code,'syntax')
  assert.equal(read(dest),unchanged)
  const aux = ['--aux','examples/thesis.aux','--aux','examples/chapter.aux']
  assert.equal(run([...books,...aux,'--strict']).stdout,ordered)
  assert.equal(run([...books,...aux,'--standard','2025','--strict']).stdout,current.stdout)
  assert.equal(run([...books,...aux,'--compare','--format','json']).stdout,
    run([...books,'--order',manifest,'--compare','--format','json']).stdout)
  for (const [main,child] of [
    [aux[1],resolve(aux[3])], [resolve(aux[1]),aux[3]]
  ]) {
    assert.equal(run([...books,'--aux',main,'--aux',child,'--strict']).stdout,ordered)
  }
  const auxMissing = run([...books,...aux.slice(0,2),'--report-json','-o',dest],1)
  const error = JSON.parse(auxMissing.stderr)[0]
  assert.equal(error.code,'aux-missing')
  assert.equal(error.source,'examples/thesis.aux:line 3')
  assert.equal(read(dest),unchanged)
  const auxInput = '\\citation{river,paper-b,river,zhou}\n'
  assert.equal(run([...books,'--aux','-'],0,auxInput).stdout,ordered)
  const auxFile = join(tmp,'论文.aux')
  writeFileSync(auxFile,auxInput)
  const parent = join(tmp,'论文 主文件.aux')
  writeFileSync(parent,'\uFEFF\\relax\r\n\\@input{论文.aux}\r\n')
  writeFileSync(auxFile,auxInput.replaceAll('\n','\r\n'))
  const cross = run([...books,'--aux',parent,'--aux',auxFile,'--strict','-o',dest])
  assert.equal(cross.stdout,'')
  assert.equal(read(dest),ordered)
  writeFileSync(auxFile,auxInput)
  const auxAlias = join(tmp,'aux-hl')
  linkSync(auxFile,auxAlias)
  for (const out of [auxFile,auxAlias]) run([...books,'--aux',auxFile,'-o',out],1)
  assert.equal(read(auxFile),auxInput)
  run([...books,'--aux','-','--order',manifest],2)
  run(['-','--input','bibtex','--aux','-'],2)
  run([...books,'--aux','-','--aux','-'],2)
  assert.equal(JSON.parse(run([...books,'--aux',missing,'--report-json'],1).stderr)[0].source,missing)
  const nodepth = run([...books,'--aux','-','--strict','--report-json'],1,'\\citation{zhou}\n\\@input{no.aux}\n')
  assert.equal(JSON.parse(nodepth.stderr)[0].source,'-:line 2')
  for (const style of ['numeric','author-year']) {
    for (const ext of ['bib','json']) {
      const r = run(['examples/research.'+ext,'--standard','2025','--style',style,'--strict'])
      assert.equal(r.stderr,'')
      assert.equal(r.stdout,read('examples/research-'+style+'.txt'))
    }
  }
  const project = ['examples/verified.bib','examples/chapters.json','examples/conference.bib','examples/latex/symbols.json']
  for (const standard of ['2015','2025']) {
    const opts = [...project,'--order','examples/latex/keys.txt','--format','bbl','--standard',standard]
    const bbl = run([...opts,'--strict'])
    assert.equal(bbl.stderr,'')
    assert.equal(bbl.stdout,read('examples/latex/expected-'+standard+'.bbl'))
    assert.deepEqual(JSON.parse(run([...opts,'--check','--report-json']).stderr),[])
    run([...opts,'--strict','-o',dest])
    assert.equal(read(dest),bbl.stdout)
  }
  const saved = read(dest)
  const opts = ['--format','bbl']
  run([...opts,bib,'--style','author-year'],2)
  run([...opts,bib,'--compare'],2)
  const malformed = JSON.stringify({type:'book',id:'bad%key',title:'unsafe'})
  for (const extra of [['-o',dest],['--check']]) {
    const r = run([...opts,'-','--input','csl','--report-json',...extra],1,malformed)
    assert.equal(JSON.parse(r.stderr).at(-1).code,'bbl-key')
  }
  const duplicateBbl = run([...opts,bib,bib,'--report-json','-o',dest],1)
  assert.equal(JSON.parse(duplicateBbl.stderr).at(-1).code,'bbl-duplicate')
  assert.equal(read(dest),saved)
  const sections = [...project,'--aux','examples/biblatex/sections.aux']
  const partitionError = run([...sections,'--report-json','-o',dest],1)
  assert.equal(JSON.parse(partitionError.stderr)[0].code,'aux-section')
  assert.equal(read(dest),saved)
  const only = run([...sections,'--refsection','1','--strict'])
  assert.equal(only.stdout,ordered.split('\n').slice(0,2).join('\n')+'\n')
  const first = run([...sections,'--refsection','0','--compare','--format','json'])
  assert.deepEqual(JSON.parse(first.stdout).differences.map(d=>d.key),['turing1950'])
  assert.equal(JSON.parse(run([...sections,'--refsection','8','--report-json'],1).stderr)[0].code,'aux-section')
  for (const args of [[bib,'--refsection','0'],[...sections,'--refsection','0','--refsection','1'],
    [...sections,'--refsection','A'],[...sections,'--refsection','999999999999999'],
    [bib,'--format','biblatex','--compare'],[bib,'--format','bbl','--style','author-year']]) run(args,2)
  for (const standard of ['2015','2025']) {
    const args = [...project,'--standard',standard,'--format','biblatex','--strict']
    const keys = read('examples/latex/keys.txt').trim().split('\n')
    const auxText = keys.map(k=>'\\abx@aux@cite{0}{'+k+'}\n\\abx@aux@segm{0}{0}{'+k+'}').join('\r\n')
    const produced = run([...args,'--aux','-'],0,auxText).stdout
    const expected = read('examples/latex/expected-'+standard+'.bbl')
    assert.deepEqual([...produced.matchAll(/^@misc\{([^,]+),/gm)].map(m=>m[1]),keys)
    assert.deepEqual([...produced.matchAll(/^  usera = \{(.+)\}$/gm)].map(m=>m[1]),
      [...expected.matchAll(/^\\bibitem\{[^}]+\} (.+)$/gm)].map(m=>m[1]))
    assert.equal(run([...args,'--order','examples/latex/keys.txt']).stdout,produced)
  }
  const ay = ['--format','biblatex','--style','author-year']
  const peers = 'examples/biblatex/peers.bib'
  for (const standard of ['2015','2025']) {
    const args = [peers,...ay,'--standard',standard,'--strict']
    const authors = standard==='2015'?['DOE','TURING']:['Doe','Turing']
    const outputs = ['bib','json'].map(ext=>run([...args,'examples/verified.'+ext,'examples/chapters.'+ext,
      '--order','examples/biblatex/author-year.keys']).stdout)
    assert.equal(outputs[0],outputs[1])
    const out = outputs[0]
    assert.deepEqual([...out.matchAll(/^@misc\{([^,]+),/gm)].map(m=>m[1]),['zhong2014','zhou','doe-a','doe-b','turing1950'])
    assert.ok(out.includes('shortauthor = {{钟赛香等}}') && out.includes('shortauthor = {{'+authors[1]+'}}'))
    assert.ok(out.includes('usera = {'+authors[0]+' J, 2024a. River maps[M]'))
    assert.ok(out.includes('usera = {'+authors[0]+' J, 2024b. Water maps[M]'))
    assert.equal(run([...args,'--aux','-'],0,'\\abx@aux@cite{0}{doe-b}\n').stdout.includes('2024b.'),false)
    const selected = run([...sections,...ay,'--refsection','1','--standard',standard]).stdout
    assert.deepEqual([...selected.matchAll(/^@misc\{([^,]+),/gm)].map(m=>m[1]),['paper-b','river'])
  }
  for (const extra of [['-o',dest],['--check']]) {
    const missingYear = run([...ay,'-','--input','bibtex','--report-json',...extra],1,'@book{x,title={No date}}')
    assert.equal(JSON.parse(missingYear.stderr).at(-1).code,'bbl-year')
    assert.equal(read(dest),saved)
  }
  run(['-','--input','csl','--format','biblatex','-o',dest],1,malformed)
  assert.equal(read(dest),saved)
  const batch = [peers,'examples/verified.bib','--aux','-','--refsection','all','--format','biblatex']
  const parts = ['\\abx@aux@cite{42}{doe-b}','\\abx@aux@cite{0}{zhong2014}',
    '\\abx@aux@cite{0}{doe-b}','\\abx@aux@cite{0}{doe-a}','\\abx@aux@cite{42}{doe-b}'].join('\r\n')
  const sectionsExpected = [{id:0,file:'section-0.bib',keys:['zhong2014','doe-b','doe-a']},
    {id:42,file:'section-42.bib',keys:['doe-b']}]
  for (const standard of ['2015','2025']) for (const style of ['numeric','author-year']) {
    const folder = join(tmp,'独立 书目-'+style+standard)
    const args = [...batch,'--standard',standard,'--style',style,'--strict','--report-json']
    assert.deepEqual(JSON.parse(run([...args,'--check'],0,parts).stderr),[])
    const exported = run([...args,'-o',folder],0,parts)
    assert.equal(exported.stdout,'')
    assert.deepEqual(JSON.parse(exported.stderr),[])
    const index = read(join(folder,'index.json'))
    assert.deepEqual(JSON.parse(index),{style,standard,sections:sectionsExpected})
    for (const {id,file} of sectionsExpected) {
      assert.equal(read(join(folder,file)),run(args.map(a=>a==='all'?String(id):a),0,parts).stdout)
    }
    const refused = run([...args,'-o',folder],1,parts)
    assert.equal(JSON.parse(refused.stderr).at(-1).code,'io')
    assert.equal(read(join(folder,'index.json')),index)
  }
  for (const args of [batch,[...batch,'--refsection','1','--check'],[...batch,'--refsection','all','--check'],
    [...batch,'--check','--compare'],[...batch,'--check','--format','bbl'],[...batch,'-o','-']]) run(args,2,parts)
  const aborted = join(tmp,'aborted')
  const late = run([...batch,'--report-json','-o',aborted],1,parts+'\n\\abx@aux@cite{43}{missing}')
  const [diagnostic] = JSON.parse(late.stderr)
  assert.match(diagnostic.message,/分区 43/)
  assert.equal(diagnostic.source,'-:line 6')
  assert.equal(diagnostic.code,'order-unknown')
  const noYear = join(tmp,'incomplete.bib')
  writeFileSync(noYear,'@book{new,title={No date}}')
  for (const extra of [['--check'],['-o',aborted]]) {
    const bad = run([...batch,noYear,...extra,'--style','author-year','--report-json'],1,
      parts+'\n\\abx@aux@cite{44}{new}')
    assert.equal(JSON.parse(bad.stderr).at(-1).code,'bbl-year')
  }
  run([...batch,noYear,'--strict','-o',aborted],3,parts+'\n\\abx@aux@cite{44}{new}')
  assert.equal(existsSync(aborted),false)
  run([...batch,'-o',dest],1,parts)
  assert.equal(read(dest),saved)
  run([...batch,'-o',join(aborted,'missing')],1,parts)
  assert.equal(existsSync(aborted),false)
  console.log('CLI OK · '+checks+' runs · 20 legacy + 14 GB 2025 paired records · 2 inputs × 2 styles')
} finally {
  rmSync(tmp,{recursive:true,force:true})
}
