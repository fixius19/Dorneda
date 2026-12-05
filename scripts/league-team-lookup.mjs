const fixtureKey=s=>s.trim().normalize('NFD').replace(/[\u0300-\u036f]/g,'').toUpperCase().replace(/[^A-Z0-9]+/g,' ').trim();
export function teamLookup(names,norm,hash){
 const exact=new Map(names.map(n=>[norm(n),norm(n)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(n))]));
 const aliases=new Map();
 for(const [name,id] of exact){const k=fixtureKey(name);if(aliases.has(k)&&aliases.get(k)!==id)throw Error('Ambiguous team alias: '+k);aliases.set(k,id);}
 return {size:exact.size,get:name=>exact.get(name)??aliases.get(fixtureKey(name))};
}
