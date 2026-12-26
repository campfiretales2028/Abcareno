import {test} from 'node:test'
import assert from 'node:assert/strict'
import {clean,combine,same,empty,ids} from '../site/save.js'
const a={v:1,done:[ids[0]],cp:{id:ids[1],active:true,x:490,y:123}}
const b={v:1,done:[ids[3]],cp:{...a.cp,x:1234}}
test('Conflicting checkpoints require a choice and preserve originals',()=>{
 const snapshot=structuredClone([a,b])
 assert.throws(()=>combine(a,b))
 for(const choice of ['a','b']){
  const result=combine(a,b,choice)
  assert.deepEqual(result.done,[ids[0],ids[3]])
  assert.deepEqual(result.cp,choice==='a'?a.cp:b.cp)
 }
 assert.deepEqual(snapshot,[a,b])
})
test('Merge with empty or duplicate save is idempotent',()=>{
 assert(same(a,combine(a,a)))
 assert(same(a,combine(empty(),a)))
 assert(same(a,combine(a,empty())))
})
test('Invalid checkpoints, flags, levels and versions are rejected',()=>{
 for(const d of [{v:2},{done:['bogus']},{cp:{...a.cp,x:Infinity}},{cp:{...a.cp,id:ids[4]}},{cp:{...a.cp,active:0}}])
  assert.throws(()=>clean({...a,...d}))
})
