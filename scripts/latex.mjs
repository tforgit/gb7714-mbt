// Run only the repository's own .tex example in a fresh directory per edition.
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { constants, copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../',import.meta.url))
const fixture = join(root,'examples','latex')
const engine = process.argv[2]
assert.ok(engine === 'pdflatex' || engine === 'tectonic','Expected: node scripts/latex.mjs pdflatex|tectonic [CLI]')
const cli = resolve(process.argv[3] || join(root,'_build/js/release/build/cmd/gb7714/gb7714.js'))
const read = path => readFileSync(path,'utf8').replaceAll('\r\n','\n')
const keys = read(join(fixture,'keys.txt')).trimEnd().split('\n')
const sources = ['verified.bib','chapters.json','conference.bib','latex/symbols.json'].map(file=>join(root,'examples',file))

function run(cwd, command, args, status=0) {
  const r = spawnSync(command,args,{cwd,encoding:'utf8',timeout:150000,windowsHide:true})
  if (r.error) throw r.error
  assert.equal(r.status,status,[command,r.stdout,r.stderr].join('\n').slice(-1800))
  return r
}

console.log(run(root,engine,['--version']).stdout.split('\n')[0])
for (const standard of ['2015','2025']) {
  const cwd = mkdtempSync(join(tmpdir(),'gb7714-latex-'))
  try {
    const paper = read(join(fixture,'paper.tex'))
    writeFileSync(join(cwd,'paper.tex'),'\\def\\GBEdition{'+standard+'}\n'+paper)
    for (const name of ['methods.tex','results.tex']) {
      copyFileSync(join(fixture,name),join(cwd,name))
    }
    const compile = () => run(cwd,engine,engine === 'pdflatex'
      ? ['-no-shell-escape','-interaction=nonstopmode','-halt-on-error','paper.tex']
      : ['--untrusted','-k','--keep-logs','--reruns','0',...(process.env.GB7714_TEX_OFFLINE ? ['-C'] : []),'paper.tex'])
    compile()
    const aux = read(join(cwd,'paper.aux'))
    for (const chapter of ['methods','results']) assert.ok(aux.includes('\\@input{'+chapter+'.aux}'))
    assert.doesNotMatch(aux,/\\bibcite\{/)
    const base = [cli,...sources,'--standard',standard,'--format','bbl','--strict','--aux','paper.aux']
    // Deliberately reverse the child arguments and mix path forms.
    const args = [...base,'--aux',join(cwd,'results.aux'),'--aux','methods.aux']
    const output = ['-o','refs.bbl']
    run(cwd,process.execPath,[...args,...output])
    const expected = read(join(fixture,'expected-'+standard+'.bbl'))
    assert.equal(read(join(cwd,'refs.bbl')),expected)
    // File exists on disk, but omitting it from the explicit list must fail.
    const failed = run(cwd,process.execPath,[...base,...output,'--aux','methods.aux','--report-json'],1)
    assert.equal(failed.stdout,'')
    const error = JSON.parse(failed.stderr)[0]
    assert.equal(error.code,'aux-missing')
    assert.match(error.message,/results\.aux/)
    assert.equal(read(join(cwd,'refs.bbl')),expected)
    compile()
    compile()
    const log = read(join(cwd,'paper.log'))
    assert.doesNotMatch(log,/undefined (?:references|citations)|citation .*undefined|multiply defined|missing character|overfull|rerun to get cross-references/i)
    assert.match(log,/Output written on paper\.(pdf|xdv) \(1 page[,)]/)
    const finalAux = read(join(cwd,'paper.aux'))
    const labels = [...finalAux.matchAll(/\\bibcite\{([^}]+)\}\{(\d+)\}/g)].map(m=>[m[1],Number(m[2])])
    assert.deepEqual(labels,keys.map((key,i)=>[key,i+1]))
    const pdf = readFileSync(join(cwd,'paper.pdf'))
    assert.equal(pdf.subarray(0,5).toString(),'%PDF-')
    assert.ok(pdf.subarray(-128).toString('latin1').trimEnd().endsWith('%%EOF'))
    // Reimport LaTeX's new .aux including the generated \bibcite directives.
    assert.equal(run(cwd,process.execPath,args).stdout,expected)
    if (process.env.GB7714_PDF_DIR) {
      const dir = resolve(process.env.GB7714_PDF_DIR)
      mkdirSync(dir,{recursive:true})
      copyFileSync(join(cwd,'paper.pdf'),join(dir,'gb7714-'+standard+'.pdf'),constants.COPYFILE_EXCL)
    }
    console.log('LaTeX OK · '+standard+' · '+labels.map(([k,n])=>k+'='+n).join(', ')+' · '+pdf.length+' PDF bytes')
  } finally {
    rmSync(cwd,{recursive:true,force:true})
  }
}
