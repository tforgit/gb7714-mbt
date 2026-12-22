// A real backend pass. No generated Biber .bbl is bundled or emulated.
import assert from 'node:assert/strict'
import {copyFileSync,mkdtempSync,rmSync,writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join,resolve} from 'node:path'
import {checkPaper,read,reportFailure,root,run} from './tex-test.mjs'

const cli = resolve(process.argv[2] || join(root,'_build/js/release/build/cmd/gb7714/gb7714.js'))
const sources = ['verified.bib','chapters.json','conference.bib','latex/symbols.json'].map(f=>join(root,'examples',f))
const keys = read(join(root,'examples/latex/keys.txt')).trim().split('\n')

// A previous fixture may go stale as biblatex evolves. Compare how the CLI
// sees the live .aux and the hand-written one, ignoring unrelated metadata.
function testSections() {
  const dir = mkdtempSync(join(tmpdir(),'gb7714-sections-'))
  try {
    const fixture = join(root,'examples/biblatex')
    copyFileSync(join(fixture,'sections.tex'),join(dir,'paper.tex'))
    writeFileSync(join(dir,'edition.bib'),'')
    run(dir,'pdflatex',['-no-shell-escape','-halt-on-error','-interaction=nonstopmode','paper.tex'])
    for (const [id,expected] of [['0',['turing1950']],['1',['river','paper-b']]]) {
      const args = [cli,...sources,'--refsection',id,'--format','biblatex','--strict','--aux']
      const live = run(dir,process.execPath,[...args,'paper.aux'])
      assert.equal(live,run(dir,process.execPath,[...args,join(fixture,'sections.aux')]))
      assert.deepEqual([...live.matchAll(/^@misc\{([^,]+),/gm)].map(m=>m[1]),expected)
    }
    console.log('Live biblatex sections 0 and 1 agree with separate key lists')
  } finally {
    rmSync(dir,{recursive:true,force:true})
  }
}

function test(standard) {
  const dir = mkdtempSync(join(tmpdir(),'gb7714-biber-'))
  try {
    for (const f of ['paper.tex','gb7714-driver.tex']) copyFileSync(join(root,'examples/biblatex',f),join(dir,f))
    const compile = () => run(dir,'pdflatex',['-no-shell-escape','-halt-on-error','-interaction=nonstopmode','paper.tex'])
    const data = join(dir,'edition.bib')
    writeFileSync(data,'')
    compile()
    const args = [cli,...sources,'--aux','paper.aux','--standard',standard,'--format','biblatex','--strict']
    run(dir,process.execPath,[...args,'-o','edition.bib'])
    const before = read(data)
    assert.deepEqual([...before.matchAll(/^@misc\{([^,]+),/gm)].map(m=>m[1]),keys)
    const oracle = read(join(root,'examples/latex/expected-'+standard+'.bbl'))
    const bodies = [...oracle.matchAll(/^\\bibitem\{[^}]+\} (.+)$/gm)].map(m=>m[1])
    assert.equal(bodies.length,keys.length)
    assert.deepEqual([...before.matchAll(/^  usera = \{(.+)\}$/gm)].map(m=>m[1]),bodies)
    run(dir,'biber',['paper'])
    const bbl = read(join(dir,'paper.bbl'))
    assert.deepEqual([...bbl.matchAll(/\\entry\{([^}]+)\}/g)].map(m=>m[1]),keys)
    compile()
    compile()
    checkPaper(dir)
    const text = run(dir,'pdftotext',['-enc','UTF-8','-layout','paper.pdf','-']).replace(/\s+/g,' ')
    const refs = text.slice(text.indexOf('References'))
    assert.ok(text.includes('References') && text.includes('[2, 3]'),text)
    assert.deepEqual([...refs.matchAll(/\[([1-5])\]/g)].map(m=>m[1]),['1','2','3','4','5'])
    assert.ok(refs.includes(standard==='2015'?'TURING A M':'Turing A M'),refs)
    assert.equal(refs.includes('2025-01-08'),standard==='2015')
    assert.ok(refs.includes('50%') && refs.includes('#2'),refs)
    assert.equal(run(dir,process.execPath,args),before)
    const summary = 'Biber OK '+standard+' · '+keys.join(', ')+' · PDF text and reimport matched'
    console.log(summary)
    if (process.env.GITHUB_ACTIONS) console.log('::notice::'+summary)
  } finally {
    rmSync(dir,{recursive:true,force:true})
  }
}

try {
  console.log(run(root,'biber',['--version']).trim())
  testSections()
  for (const standard of ['2015','2025']) test(standard)
} catch (error) {
  reportFailure(error)
}
