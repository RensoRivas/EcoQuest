// null/missing are not silently converted to an empty, verified result.
export function collectionEvidence(value,{complete=false}={}) {
  if(value===undefined)return {state:'missing',sufficient:false,rows:null};
  if(value===null)return {state:'null',sufficient:false,rows:null};
  if(!Array.isArray(value))return {state:'invalid',sufficient:false,rows:null};
  return {state:value.length?'rows':'empty',sufficient:complete,rows:value};
}
export function filterEvidence(value,predicate,options) {
  const result=collectionEvidence(value,options);
  return {...result,matches:result.rows===null?null:result.rows.filter(predicate)};
}
