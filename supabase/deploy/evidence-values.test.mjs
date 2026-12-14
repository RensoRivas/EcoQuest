import test from 'node:test';
import assert from 'node:assert/strict';
import {collectionEvidence,filterEvidence} from './evidence-values.mjs';
test('null does not throw or claim an empty verified grant set',()=>{
  assert.deepEqual(filterEvidence(null,()=>true,{complete:true}),{state:'null',sufficient:false,rows:null,matches:null});
});
test('missing evidence stays insufficient',()=>assert.equal(collectionEvidence(undefined,{complete:true}).state,'missing'));
test('an explicit empty complete catalog is valid empty evidence',()=>assert.deepEqual(collectionEvidence([],{complete:true}),{state:'empty',sufficient:true,rows:[]}));
test('an empty catalog without completeness evidence is insufficient',()=>assert.equal(collectionEvidence([]).sufficient,false));
test('wrongly shaped evidence is rejected without TypeError',()=>assert.equal(filterEvidence({},()=>true).state,'invalid'));
test('an empty filtered subset does not erase observed source rows',()=>{
  const r=filterEvidence([{role:'anon'}],x=>x.role==='authenticated',{complete:true});
  assert.equal(r.state,'rows');assert.equal(r.rows.length,1);assert.deepEqual(r.matches,[]);assert.equal(r.sufficient,true);
});
