import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { performance } from 'node:perf_hooks'
const cli = process.argv[2] || '_build/js/release/build/cmd/gb7714/gb7714.js'
const n = 10000
const data = Array.from({length:n},(_,i)=>
  '@article{k'+i+',author={Jane Doe},title={Records '+(n-i)+'},journal={Demo},year=2024,volume=1,pages={2--3},doi={10.5555/'+i+'}}'
).join('\n')
for (const style of ['numeric','author-year']) {
  const start = performance.now()
  const r = spawnSync(process.execPath,[cli,'-','--input','bibtex','--style',style,'--strict'],
    {encoding:'utf8',input:data,maxBuffer:8*1024*1024,timeout:60000})
  const ms = Math.round(performance.now()-start)
  assert.equal(r.status,0,r.stderr?.slice(0,300) || r.error?.message)
  assert.equal(r.stdout.trimEnd().split('\n').length,n)
  assert.equal(new Set(r.stdout.match(/DOI:10\.5555\/[0-9]+/g)).size,n)
  console.log(style,n,'records',ms,'ms',Buffer.byteLength(r.stdout),'bytes')
}
