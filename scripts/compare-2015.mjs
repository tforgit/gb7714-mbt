// Optional upgrade check. Supply the bundled CLI from the previous release.
// Compare the same files in the same runtime, including failures and diagnostics.
import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { resolve } from 'node:path'
const old = process.argv[2]
if (!old) throw new Error('Pass a path to a 0.3.0 or 0.4.0 gb7714.cjs file')
const current = resolve(process.argv[3] || '_build/js/release/build/cmd/gb7714/gb7714.js')
function capture(cli,args,input='') {
  const p = spawnSync(process.execPath,[cli,...args],{input,encoding:'utf8',timeout:15000})
  if (p.error) throw p.error
  assert.notEqual(p.status,null)
  return {status:p.status,stdout:p.stdout,stderr:p.stderr}
}
const baseline = capture(old,['--version']).stdout.trim()
assert.match(baseline,/^gb7714 0\.[34]\.0$/)
assert.notEqual(capture(current,['--version']).stdout.trim(),baseline)
let cases = 0
function compare(args,input) {
  const legacy = capture(old,args,input)
  for (const extra of [[],['--standard','2015']]) {
    const invocation = args.concat(extra)
    assert.deepEqual(capture(current,invocation,input),legacy,invocation.join(' '))
  }
  cases++
}
for (const style of ['numeric','author-year']) {
  for (const group of ['mixed','chapters','verified']) {
    for (const ext of ['bib','json']) {
      const args = ['examples/'+group+'.'+ext,'--style',style,'--strict']
      compare(args)
      compare([...args,'--format','markdown'])
    }
  }
  compare(['examples/conference.bib','examples/chapters.json','--order','examples/order.txt','--strict','--style',style])
}
compare(['examples/issues.bib','--report-json'])
compare(['examples/issues.bib','--check','--report-json'])
compare(['examples/verified.bib','examples/verified.json','--check','--report-json'])
compare(['-','--input','csl','--report-json'],'[{')
compare(['-','--input','bibtex','--report-json'],'@article{a,title=,}')
compare(['examples/chapters.json','--order','-','--report-json'],'river\nmissing')
console.log('2015 compatibility OK · '+cases+' scenarios × default and explicit 2015')

if (baseline === 'gb7714 0.4.0') {
  let extraCases = 0
  for (const style of ['numeric','author-year']) {
    for (const ext of ['bib','json']) {
      for (const format of ['text','markdown']) {
        const args = ['examples/gb2025.'+ext,'--standard','2025','--format',format,'--style',style,'--strict']
        const before = capture(old,args)
        assert.equal(before.status,0,before.stderr)
        assert.deepEqual(capture(current,args),before,args.join(' '))
        extraCases++
      }
    }
  }
  console.log('2025 compatibility OK · '+extraCases+' scenarios')
}
