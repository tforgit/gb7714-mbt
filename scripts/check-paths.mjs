// Check the actual tracked tree before publishing a zip or making a Windows checkout.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
const paths = execFileSync('git',['ls-files','-z'],{encoding:'utf8'}).split('\0').filter(Boolean)
const seen = new Map()
for (const path of paths) {
  let prefix = ''
  for (const part of path.split('/')) {
    assert.doesNotMatch(part,/^(?:con|prn|aux|nul|(?:com|lpt)[1-9¹²³]) *(?:\.|$)|[<>:"\\|?*\x00-\x1f]|[. ]$/i,path)
    prefix += '/' + part
    const key = prefix.normalize('NFC').toLowerCase()
    assert.equal(seen.get(key) ?? prefix,prefix,'Case or normalization collision at '+prefix)
    seen.set(key,prefix)
  }
}
console.log('Portable paths OK · '+paths.length+' tracked files')
