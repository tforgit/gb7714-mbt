import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { performance } from 'node:perf_hooks'
const cli = process.argv[2] || '_build/js/release/build/cmd/gb7714/gb7714.js'
const n = 10000
const data = Array.from({length:n},(_,i)=>
  '@article{k'+i+',author={Jane Doe},title={Records '+(n-i)+'},journal={Demo},year=2024,volume=1,pages={2--3},doi={10.5555/'+i+'}}'
).join('\n')
for (const [standard,style] of [['2015','numeric'],['2015','author-year'],['2025','numeric'],['2025','author-year']]) {
  const start = performance.now()
  const r = spawnSync(process.execPath,[cli,'-','--input','bibtex','--style',style,'--standard',standard,'--strict'],
    {encoding:'utf8',input:data,maxBuffer:8*1024*1024,timeout:60000})
  const ms = Math.round(performance.now()-start)
  assert.equal(r.status,0,r.stderr?.slice(0,300) || r.error?.message)
  assert.equal(r.stdout.trimEnd().split('\n').length,n)
  assert.equal(new Set(r.stdout.match(/DOI:10\.5555\/[0-9]+/g)).size,n)
  assert.ok(r.stdout.includes(standard === '2025' ? 'Doe J' : 'DOE J'))
  console.log(standard,style,n,'records',ms,'ms',Buffer.byteLength(r.stdout),'bytes')
}

// Alternate sources at every citation. Each key is then cited again in reverse.
const tmp = mkdtempSync(join(tmpdir(), 'gb7714-order-'))
try {
  const bib = join(tmp,'even.bib')
  const csl = join(tmp,'odd.json')
  writeFileSync(bib,data.split('\n').filter((_,i)=>i%2===0).join('\n'))
  const articles = Array.from({length:n/2},(_,j)=>{
    const i = 2*j+1
    return {id:'k'+i,type:'article-journal',author:[{given:'Jane',family:'Doe'}],
      title:'Records '+(n-i),'container-title':'Demo',issued:{'date-parts':[[2024]]},
      volume:1,page:'2-3',DOI:'10.5555/'+i}
  })
  writeFileSync(csl,JSON.stringify(articles))
  const keys = Array.from({length:n},(_,i)=>'k'+(n-1-i))
  const input = keys.concat([...keys].reverse()).join('\n')
  const start = performance.now()
  const r = spawnSync(process.execPath,[cli,bib,csl,'--order','-','--strict'],
    {encoding:'utf8',input,maxBuffer:8*1024*1024,timeout:60000})
  const ms = Math.round(performance.now()-start)
  assert.equal(r.status,0,r.stderr?.slice(0,300) || r.error?.message)
  const rows = r.stdout.trimEnd().split('\n')
  assert.equal(rows.length,n)
  for (const [i,row] of rows.entries()) {
    assert.ok(row.startsWith('['+(i+1)+'] '),row)
    assert.ok(row.endsWith('DOI:10.5555/'+(n-1-i)+'.'),row)
  }
  console.log('mixed-order',2*n,'citations',rows.length,'records',ms,'ms',Buffer.byteLength(r.stdout),'bytes')

  // The auxiliary input repeats each source key, ten citations per TeX command.
  const citations = keys.concat([...keys].reverse())
  const commands = []
  for (let i=0; i<citations.length; i+=10) {
    commands.push('\\citation{'+citations.slice(i,i+10).join(',')+'}')
  }
  const aux = commands.join('\n')
  const begin = performance.now()
  const result = spawnSync(process.execPath,[resolve(cli),'even.bib','odd.json','--aux','-','--compare','--format','json'],
    {cwd:tmp,encoding:'utf8',input:aux,maxBuffer:16*1024*1024,timeout:60000})
  const elapsed = Math.round(performance.now()-begin)
  assert.equal(result.status,0,result.stderr?.slice(0,300) || result.error?.message)
  const report = JSON.parse(result.stdout)
  assert.deepEqual([report.total,report.changed,report.moved,report.differences.length],[n,n,0,n])
  assert.deepEqual(report.diagnostics_2015,[])
  assert.deepEqual(report.diagnostics_2025,[])
  for (const [i,entry] of report.differences.entries()) {
    assert.equal(entry.key,keys[i])
    for (const edition of ['2015','2025']) {
      assert.equal(entry['position_'+edition],i+1)
      assert.ok(entry['text_'+edition].endsWith('DOI:10.5555/'+(n-1-i)+'.'))
    }
  }
  console.log('aux-compare',2*n,'citations',report.total,'records',elapsed,'ms',Buffer.byteLength(result.stdout),'bytes')

  // Verify the Biber export itself. No TeX installation or Biber timing here.
  const abx = ['\\abx@aux@cite{0}{other}',...citations.map(k=>'\\abx@aux@cite{1}{'+k+'}')].join('\n')
  const ayStart = performance.now()
  const ay = spawnSync(process.execPath,[resolve(cli),'even.bib','odd.json','--aux','-','--refsection','1',
    '--style','author-year','--format','biblatex','--standard','2025','--strict'],
    {cwd:tmp,encoding:'utf8',input:abx,maxBuffer:16*1024*1024,timeout:60000})
  const ayTime = Math.round(performance.now()-ayStart)
  assert.equal(ay.status,0,ay.stderr?.slice(0,300) || ay.error?.message)
  const ordered = Array.from({length:n},(_,i)=>String(i+1)).sort()
  const records = ay.stdout.split(/^@misc\{/m).slice(1)
  assert.equal(records.length,n)
  for (const [i,record] of records.entries()) {
    const index = n-Number(ordered[i])
    assert.ok(record.startsWith('k'+index+',\n'))
    assert.ok(record.includes('sortkey = {'+String(i+1).padStart(String(n).length,'0')+'}'))
    assert.ok(record.includes('DOI:10.5555/'+index+'.}'))
  }
  assert.ok(records[25].includes('2024z.'))
  assert.ok(records[26].includes('2024aa.'))
  console.log('biblatex-author-year',2*n,'citations',records.length,'records',ayTime,'ms',Buffer.byteLength(ay.stdout),'bytes')

  // Interleave 100 independent sections. Include the same anchor in every
  // bibliography and verify all ranks against an independent title sort.
  const count = 100
  const groups = Array.from({length:count},()=>new Set(['k0']))
  const lines = groups.map((_,i)=>'\\abx@aux@cite{'+i+'}{k0}')
  for (const key of citations) {
    const id = Number(key.slice(1))%count
    groups[id].add(key)
    lines.push('\\abx@aux@cite{'+id+'}{'+key+'}')
  }
  const source = lines.join('\n')
  const startAll = performance.now()
  const batch = spawnSync(process.execPath,[resolve(cli),'even.bib','odd.json','--aux','-','--refsection','all',
    '--style','author-year','--format','biblatex','--standard','2025','--strict','-o','out'],
    {cwd:tmp,encoding:'utf8',input:source,timeout:60000})
  const elapsedAll = Math.round(performance.now()-startAll)
  assert.equal(batch.status,0,batch.stderr?.slice(0,300) || batch.error?.message)
  const read = file=>readFileSync(join(tmp,'out',file),'utf8')
  const {sections} = JSON.parse(read('index.json'))
  assert.equal(sections.length,count)
  let total = 0
  for (const [id,part] of sections.entries()) {
    assert.equal(part.id,id)
    assert.deepEqual(part.keys,[...groups[id]])
    const expected = [...groups[id]].map(key=>String(n-Number(key.slice(1)))).sort()
    const rows = read(part.file).split(/^@misc\{/m).slice(1)
    assert.equal(rows.length,expected.length)
    total+=rows.length
    for (const [i,row] of rows.entries()) {
      assert.ok(row.startsWith('k'+(n-Number(expected[i]))+',\n'))
      assert.ok(row.includes('sortkey = {'+String(i+1).padStart(String(rows.length).length,'0')+'}'))
    }
    assert.match(rows[0],/2024a\./)
    assert.match(rows[26],/2024aa\./)
  }
  assert.equal(total,n+count-1)
  console.log('refsection-all',lines.length,'citations',sections.length,'sections',total,'records',elapsedAll,'ms')
} finally {
  rmSync(tmp,{recursive:true,force:true})
}
