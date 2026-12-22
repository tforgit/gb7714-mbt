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
const sources = ['verified.bib','chapters.json'].map(f=>join(root,'examples',f))
const keys = read(join(fixture,'keys.txt')).trim().split('\n')

function test(cls,standard,biber=false) {
  const sample = cls+(biber?'-biber':'')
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
    copyFileSync(join(fixture,'body.tex'),join(dir,'body.tex'))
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
    run(dir,process.execPath,[...args,'--aux','paper.aux','-o',output])
    const content = read(join(dir,output))
    assert.equal(content,run(dir,process.execPath,[...args,'--order',join(fixture,'keys.txt')]))
    assert.ok(content.includes('钟赛香，曲波，苏香燕，等.'))
    assert.ok(content.includes('周南. 文献去重[M]//李林. 数字图书馆.'))
    assert.ok(content.includes(standard==='2015'?'TURING A M.':'Turing A M.'))
    assert.equal(content.includes('[2025-01-08]'),standard==='2015')
    if (biber) {
      run(dir,'biber',['paper'])
      const result = read(join(dir,'paper.bbl'))
      assert.deepEqual([...result.matchAll(/\\entry\{([^}]+)\}/g)].map(m=>m[1]),keys)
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
      const page = n => run(dir,'pdftotext',['-enc','UTF-8','-f',n,'-l',n,'-layout','paper.pdf','-']).replace(/\s/g,'')
      const body = page('1')
      const refs = page('2')
      assert.ok(body.includes('中英文参考文献') && body.includes('7714') && body.includes(standard),body)
      assert.deepEqual([...refs.matchAll(/\[(\d+)\]/g)].map(m=>m[1]),['1','2','3','4'],refs)
      assert.ok(refs.includes('地理学报') && refs.includes('数字图书馆'),refs)
      assert.ok(refs.includes(standard==='2015'?'TURINGAM':'TuringAM'),refs)
      assert.equal(refs.includes('2025-01-08'),standard==='2015')
    }
    if (process.env.GB7714_PDF_DIR) {
      const dest = resolve(process.env.GB7714_PDF_DIR)
      mkdirSync(dest,{recursive:true})
      copyFileSync(join(dir,'paper.pdf'),join(dest,sample+'-'+standard+'.pdf'),constants.COPYFILE_EXCL)
    }
    const summary = [version,biber?'Biber':'natbib',standard,'4 labels, 2 pages and stable reimport'].join(' · ')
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
    for (const standard of ['2015','2025']) test('thuthesis',standard,true)
  }
} catch (error) {
  reportFailure(error)
}
