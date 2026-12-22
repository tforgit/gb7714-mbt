import {spawnSync} from 'node:child_process'
import {readFileSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {join} from 'node:path'
import assert from 'node:assert/strict'

export const root = fileURLToPath(new URL('../',import.meta.url))
export const read = path => readFileSync(path,'utf8').replaceAll('\r\n','\n')
export function run(cwd,cmd,args) {
  const r = spawnSync(cmd,args,{cwd,encoding:'utf8',timeout:150000,windowsHide:true,maxBuffer:4*1024*1024})
  if (r.error) throw r.error
  if (r.status !== 0) throw new Error(cmd+' failed\n'+(r.stdout+'\n'+r.stderr).slice(-1600))
  return r.stdout
}
export function checkPaper(cwd) {
  const log = read(join(cwd,'paper.log'))
  const failure = log.split('\n').find(l=>/undefined (?:references|citations)|citation .*undefined|multiply defined|missing character|overfull|rerun to get cross-references|please \(re\)run (?:biber|latex)/i.test(l))
  assert.equal(failure,undefined,'Unresolved LaTeX warning: '+failure)
  const pdf = readFileSync(join(cwd,'paper.pdf'))
  assert.equal(pdf.subarray(0,5).toString(),'%PDF-')
  assert.ok(pdf.subarray(-128).toString('latin1').trimEnd().endsWith('%%EOF'))
  return log
}
export function reportFailure(error) {
  const message = String(error.message).replaceAll('%','%25').replaceAll('\r','%0D').replaceAll('\n','%0A')
  if (process.env.GITHUB_ACTIONS) console.log('::error::'+message)
  console.error(error)
  process.exitCode = 1
}
