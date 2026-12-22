// Compile only the bundled project. Each document uses a fresh directory,
// one shared source collection and three distinct Biber resources.
import assert from 'node:assert/strict'
import {constants,copyFileSync,mkdirSync,mkdtempSync,readdirSync,rmSync,writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join,resolve} from 'node:path'
import {checkPaper,read,reportFailure,root,run} from './tex-test.mjs'

const engine = process.argv[2]
assert.ok(['xelatex','tectonic'].includes(engine),'Expected: node scripts/thesis.mjs xelatex|tectonic [CLI]')
const cli = resolve(process.argv[3] || join(root,'_build/js/release/build/cmd/gb7714/gb7714.js'))
const examples = join(root,'examples')
const sources = ['verified.bib','chapters.json','biblatex/peers.bib'].map(x=>join(examples,x))
const files = ['paper','method','results','supplement'].flatMap(name=>['--aux',name+'.aux'])
const keys = [['doe-b','doe-a','zhong2014'],['turing1950','doe-b','zhou'],['zhou','turing1950']]
const sorted = [['zhong2014','doe-a','doe-b'],['zhou','doe-b','turing1950'],['zhou','turing1950']]
const titles = ['方法章参考文献','结果章参考文献','附录参考文献']
const markers = {'doe-b':'Watermaps','doe-a':'Rivermaps',zhong2014:'10.11821/dlxb201408005',
  turing1950:'10.1093/mind/LIX.236.433',zhou:'文献去重'}

function checkBiber(dir,byYear) {
  assert.doesNotMatch(read(join(dir,'paper.blg')),/\b(?:WARN|ERROR|FATAL) -/)
  const bbl = read(join(dir,'paper.bbl'))
  const groups = [...bbl.matchAll(/\\refsection\{(\d+)\}([\s\S]*?)\\endrefsection/g)]
    .filter(m=>m[2].includes('\\entry{'))
  assert.deepEqual(groups.map(m=>Number(m[1])),[1,2,3])
  for (const [i,group] of groups.entries()) {
    // A single refsection can have several views. In particular, thuthesis
    // emits both the default and the prefixed appendix context. Validate
    // every list separately so true duplicates within a list still fail.
    const lists = [...group[2].matchAll(/\\datalist\[entry\]\{([^}]+)\}([\s\S]*?)\\enddatalist/g)]
    const contexts = new Set()
    const expected = (byYear?sorted:keys)[i]
    assert.ok(lists.length,'Missing entry list for section '+group[1])
    for (const [,context,body] of lists) {
      assert.ok(!contexts.has(context),'Duplicate Biber context '+context)
      contexts.add(context)
      const entries = [...body.matchAll(/\\entry\{([^}]+)\}/g)].map(m=>m[1])
      assert.deepEqual(entries,expected,'Unexpected entries for section '+group[1]+' in '+context)
      const suffix = [...body.matchAll(/\\field\{extradate\}\{(\d+)\}/g)].map(m=>m[1])
      assert.deepEqual(suffix,byYear && !i?['1','2']:[])
    }
    assert.equal((group[2].match(/\\entry\{/g)||[]).length,expected.length*lists.length)
  }
}

function checkPages(dir,standard,byYear,cls) {
  const pages = process.env.GB7714_PDFIUM
    ? JSON.parse(run(dir,process.env.GB7714_PYTHON || 'python',
      ['-I',join(root,'scripts/pdf-pages.py'),process.env.GB7714_PDFIUM]))
    : run(dir,'pdftotext',['-enc','UTF-8','-layout','paper.pdf','-']).trimEnd().split('\f')
  const normalized = pages.map(p=>p.replace(/\s/g,''))
  assert.ok(normalized[0].includes('分章书目中的引文一致性') && normalized[0].includes(standard))
  assert.ok(normalized.some(p=>p.includes('摘要') && p.includes('引文消歧')))
  assert.ok(normalized.some(p=>p.includes('Abstract') && p.includes('disambiguation')))
  assert.ok(normalized.some(p=>/目录.*研究方法.*结果分析.*样本核对表/.test(p)))
  assert.doesNotMatch(normalized.join(''),/\?\?|�/)
  const doe = standard==='2015'?'DOE':'Doe'
  const turing = standard==='2015'?'TURING':'Turing'
  let prev = -1
  for (const [i,title] of titles.entries()) {
    const page = normalized.findIndex(p=>p.includes(title))
    assert.ok(page>prev,title+' missing or out of order in '+pages.length+' pages')
    prev = page
    const [body,refs] = normalized[page].split(title)
    const expected = (byYear?sorted:keys)[i]
    for (const key of Object.keys(markers)) {
      assert.equal(refs.split(markers[key]).length-1,expected.includes(key)?1:0,refs)
    }
    const observed = Object.keys(markers).filter(k=>refs.includes(markers[k]))
      .sort((a,b)=>refs.indexOf(markers[a])-refs.indexOf(markers[b]))
    assert.deepEqual(observed,expected,refs)
    if (i) assert.ok(refs.includes(turing+'AM'),refs)
    if (i===0) assert.match(body,/第2章.*附录A/)
    if (i===1) assert.match(body,/分区引用统计.*方法章43.*结果章33.*附录22/)
    if (i===2) assert.match(body,/附录A.*样本核对表/)
    if (byYear) {
      const clean = body.replace(/[,，()（）]/g,'')
      const wanted = [[doe+'2024b',doe+'2024a','钟赛香等2014',doe+'2024b'],
        [turing+'1950',doe+'2024','周南2024'],['周南2024',turing+'1950']][i]
      let offset = 0
      for (const label of wanted) {
        const pos = clean.indexOf(label,offset)
        assert.ok(pos>=0,body)
        offset = pos+label.length
      }
      if (i===0) assert.match(refs,/2024a\.Rivermaps.*2024b\.Watermaps/)
      if (i===1) assert.ok(refs.includes('2024.Watermaps'),refs)
      if (i) assert.doesNotMatch(body+refs,/2024[a-z]/)
    } else {
      // Both the citation and bibliography must use the class prefix.
      const labels = s=>[...s.matchAll(/\[((?:A\.)?\d+)\]/g)].map(m=>m[1])
      const prefix = i===2 && cls==='thuthesis'?'A.':''
      const numbered = expected.map((_,j)=>prefix+(j+1))
      assert.deepEqual(labels(refs),numbered,refs)
      assert.deepEqual(labels(body),i?numbered:[...numbered,'1'],body)
    }
  }
  return pages.length
}

function test(cls,standard,style) {
  const byYear = style==='author-year'
  const name = [cls,style,standard].join('-')
  console.log('Compiling thesis',name)
  const dir = mkdtempSync(join(tmpdir(),'gb7714-thesis-'))
  try {
    const copy = (from,file)=>copyFileSync(join(from,file),join(dir,file))
    for (const file of [cls+'.tex','thesis.tex','front.tex','method.tex','results.tex','supplement.tex']) {
      copy(join(examples,'thesis'),file)
    }
    copy(join(examples,'biblatex'),'gb7714-driver.tex')
    if (cls==='fduthesis' && process.env.GB7714_FDU_DIR) {
      for (const f of ['fduthesis.cls','fduthesis.def']) copy(process.env.GB7714_FDU_DIR,f)
    }
    // Optional flat directory for matching an older Tectonic bundle to Biber.
    const bibDir = process.env.GB7714_BIBLATEX_DIR
    if (bibDir) for (const f of readdirSync(bibDir)) {
      if (/\.(sty|bbx|cbx|def|lbx|cfg)$/.test(f)) copy(bibDir,f)
    }
    writeFileSync(join(dir,'paper.tex'),'\\def\\GBEdition{'+standard+'}\n'+
      (byYear?'\\def\\GBAuthorYear{}\n':'')+'\\input{'+cls+'.tex}\n')
    const compile = (final=false)=>run(dir,engine,engine==='xelatex'
      ? ['-no-shell-escape','-halt-on-error','-interaction=nonstopmode','paper.tex']
      : ['--untrusted','-k','--keep-logs',...(process.env.GB7714_TEX_OFFLINE?['-C']:[]),
        ...(final?['--reruns','0']:['--pass','tex']),'paper.tex'])
    compile()
    const first = read(join(dir,'paper.aux'))
    assert.match(first,/\\abx@aux@segm\{1\}\{1\}\{doe-b\}/)
    assert.match(first,/\\abx@aux@segm\{1\}\{2\}\{doe-b\}/)
    const generate = dest=>run(dir,process.execPath,[cli,...sources,...files,'--refsection','all',
      '--standard',standard,'--style',style,'--format','biblatex','--strict','-o',dest])
    generate('refs')
    const manifest = JSON.parse(read(join(dir,'refs/index.json')))
    assert.deepEqual(manifest,{standard,style,sections:keys.map((list,i)=>({
      id:i+1,file:'section-'+(i+1)+'.bib',keys:list}))})
    run(dir,'biber',['paper'])
    checkBiber(dir,byYear)
    compile()
    compile()
    compile(true)
    const log = checkPaper(dir)
    const version = log.split('\n').find(s=>s.startsWith('Document Class: '+cls+' '))
    assert.ok(version,'Missing class identity')
    const pages = checkPages(dir,standard,byYear,cls)
    generate('recheck')
    for (const file of ['index.json',...manifest.sections.map(s=>s.file)]) {
      assert.equal(read(join(dir,'recheck',file)),read(join(dir,'refs',file)))
    }
    if (process.env.GB7714_PDF_DIR) {
      const dest = resolve(process.env.GB7714_PDF_DIR)
      mkdirSync(dest,{recursive:true})
      copyFileSync(join(dir,'paper.pdf'),join(dest,name+'.pdf'),constants.COPYFILE_EXCL)
    }
    const summary = [version,style,standard,pages+' pages, 3 independent lists, 8 entries, stable reimport'].join(' · ')
    console.log(summary)
    if (process.env.GITHUB_ACTIONS) console.log('::notice::'+summary)
  } catch (error) {
    error.message = name+' · '+error.message
    reportFailure(error)
  } finally {
    rmSync(dir,{recursive:true,force:true})
  }
}

try {
  console.log(run(root,engine,['--version']).split('\n')[0],run(root,'biber',['--version']).trim())
  for (const cls of ['thuthesis','fduthesis']) {
    for (const standard of ['2015','2025']) {
      for (const style of ['numeric','author-year']) test(cls,standard,style)
    }
  }
} catch (error) {
  reportFailure(error)
}
