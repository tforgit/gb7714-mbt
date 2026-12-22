// Run only these minimal template adapters. No external source paths are
// followed from bibliography data or from LaTeX auxiliary instructions.
import assert from 'node:assert/strict'
import {constants,copyFileSync,mkdirSync,mkdtempSync,rmSync,writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join,resolve} from 'node:path'
import {checkPaper,read,reportFailure,root,run} from './tex-test.mjs'

const fixture = join(root,'examples/university')
const engine = process.argv[2]
assert.ok(['xelatex','tectonic'].includes(engine),'Expected: node scripts/university.mjs xelatex|tectonic [CLI]')
const cli = resolve(process.argv[3] || join(root,'_build/js/release/build/cmd/gb7714/gb7714.js'))
const examples = join(root,'examples')
const byAuthor = ['zhong2014','zhou','doe-a','doe-b','turing1950']

function test(cls,standard,mode='natbib') {
  const biber = mode!=='natbib'
  const authorYear = mode==='author-year'
  const sample = cls+(biber?'-'+mode:'')
  const sources = ['verified.bib','chapters.json'].map(f=>join(examples,f))
  if (authorYear) sources.push(join(examples,'biblatex/peers.bib'))
  const order = authorYear?join(examples,'biblatex/author-year.keys'):join(fixture,'keys.txt')
  const keys = authorYear?byAuthor:read(order).trim().split('\n')
  console.log('Testing',sample,standard)
  const dir = mkdtempSync(join(tmpdir(),'gb7714-campus-'))
  try {
    // Some old Tectonic bundles contain incompatible fduthesis/ctex versions.
    // Allow a local installation of the matching upstream class and definitions.
    if (cls==='fduthesis' && process.env.GB7714_FDU_DIR) {
      for (const f of ['fduthesis.cls','fduthesis.def']) {
        copyFileSync(join(process.env.GB7714_FDU_DIR,f),join(dir,f))
      }
    }
    if (biber) {
      const driver = 'gb7714-driver.tex'
      copyFileSync(join(root,'examples/biblatex',driver),join(dir,driver))
      writeFileSync(join(dir,'edition.bib'),'')
    }
    const tex = read(join(fixture,sample+'.tex'))
    writeFileSync(join(dir,'paper.tex'),'\\def\\GBEdition{'+standard+'}\n'+tex)
    const bodyFile = authorYear?'author-year-body.tex':'body.tex'
    copyFileSync(join(fixture,bodyFile),join(dir,bodyFile))
    const compile = () => run(dir,engine,engine==='xelatex'
      ? ['-no-shell-escape','-halt-on-error','-interaction=nonstopmode','paper.tex']
      : ['--untrusted','-k','--keep-logs','--reruns','0',...(process.env.GB7714_TEX_OFFLINE?['-C']:[]),'paper.tex'])
    compile()
    const initial = read(join(dir,'paper.aux'))
    if (biber) {
      assert.match(initial,/\\abx@aux@cite\{0\}\{zhong2014\}/)
    } else {
      assert.match(initial,/\\citation\{zhong2014,turing1950\}/)
      assert.doesNotMatch(initial,/\\bibcite\{/)
    }
    const output = biber?'edition.bib':'refs.bbl'
    const args = [cli,...sources,'--standard',standard,'--format',biber?'biblatex':'bbl','--strict']
    if (authorYear) args.push('--style','author-year')
    run(dir,process.execPath,[...args,'--aux','paper.aux','-o',output])
    const content = read(join(dir,output))
    assert.equal(content,run(dir,process.execPath,[...args,'--order',order]))
    if (authorYear) {
      const author = standard==='2015'?'DOE J':'Doe J'
      assert.ok(content.includes(author+', 2024a. River maps[M]'))
      assert.ok(content.includes(author+', 2024b. Water maps[M]'))
      assert.ok(content.includes('shortauthor = {{钟赛香等}}'))
    } else {
      assert.ok(content.includes('钟赛香，曲波，苏香燕，等.'))
      assert.ok(content.includes('周南. 文献去重[M]//李林. 数字图书馆.'))
      assert.ok(content.includes(standard==='2015'?'TURING A M.':'Turing A M.'))
      assert.equal(content.includes('[2025-01-08]'),standard==='2015')
    }
    if (biber) {
      run(dir,'biber',['paper'])
      const result = read(join(dir,'paper.bbl'))
      assert.deepEqual([...result.matchAll(/\\entry\{([^}]+)\}/g)].map(m=>m[1]),keys)
      if (authorYear) {
        const suffixes = [...result.matchAll(/\\field\{extradate\}\{(\d+)\}/g)].map(m=>m[1])
        assert.deepEqual(suffixes,['1','2'])
      }
      // thuthesis defers label assignment until the bibliography is printed.
      compile()
    }
    compile()
    compile()
    const log = checkPaper(dir)
    const version = log.split('\n').find(s=>s.startsWith('Document Class: '+cls+' '))
    assert.ok(version,'Missing upstream class identity')
    assert.match(log,/Output written on paper\.(pdf|xdv) \(2 pages[,)]/)
    const aux = read(join(dir,'paper.aux'))
    if (!biber) {
      // natbib wraps the label in extra groups followed by author/year data.
      const labels = [...aux.matchAll(/\\bibcite\{([^}]+)\}\{\{(\d+)\}/g)].map(m=>[m[1],Number(m[2])])
      assert.deepEqual(labels,keys.map((key,i)=>[key,i+1]))
    }
    assert.equal(run(dir,process.execPath,[...args,'--aux','paper.aux']),content)
    if (engine==='xelatex') {
      const page = n => run(dir,'pdftotext',['-enc','UTF-8','-f',n,'-l',n,'-layout','paper.pdf','-'])
      const pages = process.env.GB7714_PDFIUM
        ? JSON.parse(run(dir,'python',['-I',join(root,'scripts/pdf-pages.py'),process.env.GB7714_PDFIUM]))
        : [page('1'),page('2')]
      assert.equal(pages.length,2)
      const [body,refs] = pages.map(s=>s.replace(/\s/g,''))
      assert.ok(body.includes('7714') && body.includes(standard),body)
      assert.ok(refs.includes('地理学报') && refs.includes('数字图书馆'),refs)
      assert.ok(refs.includes(standard==='2015'?'TURINGAM':'TuringAM'),refs)
      if (authorYear) {
        // No expected name or year occurs literally in the fixture's prose.
        const citations = body.replace(/[,，()（）]/g,'')
        const doe = standard==='2015'?'DOE':'Doe'
        const turing = standard==='2015'?'TURING':'Turing'
        assert.equal(citations.split(doe+'2024b').length,3,body)
        assert.ok(citations.includes(doe+'2024a') && citations.includes(turing+'1950'),body)
        assert.ok(citations.includes('钟赛香等2014') && citations.includes('周南2024'),body)
        assert.ok(citations.indexOf('2024b')<citations.indexOf('2024a'),body)
        const markers = ['参考文献','地理学报','10.11821/dlxb201408005','文献去重',
          '2024a.Rivermaps','2024b.Watermaps','Computingmachinery','10.1093/mind/LIX.236.433']
        let position = -1
        for (const marker of markers) {
          const next = refs.indexOf(marker)
          assert.ok(next>position,refs)
          position=next
        }
        assert.doesNotMatch(refs,/\[\d+\]/)
      } else {
        assert.ok(body.includes('中英文参考文献'),body)
        assert.deepEqual([...refs.matchAll(/\[(\d+)\]/g)].map(m=>m[1]),['1','2','3','4'],refs)
        assert.equal(refs.includes('2025-01-08'),standard==='2015')
      }
    }
    if (process.env.GB7714_PDF_DIR) {
      const dest = resolve(process.env.GB7714_PDF_DIR)
      mkdirSync(dest,{recursive:true})
      copyFileSync(join(dir,'paper.pdf'),join(dest,sample+'-'+standard+'.pdf'),constants.COPYFILE_EXCL)
    }
    const label = authorYear?'Biber author-year':biber?'Biber numeric':'natbib'
    const summary = [version,label,standard,keys.length+' entries, 2 pages and stable reimport'].join(' · ')
    console.log(summary)
    if (process.env.GITHUB_ACTIONS) console.log('::notice::'+summary)
  } catch (error) {
    error.message = sample+' '+standard+' · '+error.message
    reportFailure(error)
  } finally {
    rmSync(dir,{recursive:true,force:true})
  }
}

try {
  console.log(run(root,engine,['--version']).split('\n')[0])
  for (const cls of ['thuthesis','fduthesis']) {
    for (const standard of ['2015','2025']) test(cls,standard)
  }
  if (engine==='xelatex') {
    for (const standard of ['2015','2025']) test('thuthesis',standard,'biber')
    for (const cls of ['thuthesis','fduthesis']) {
      for (const standard of ['2015','2025']) test(cls,standard,'author-year')
    }
  }
} catch (error) {
  reportFailure(error)
}
