export const ids=['level_1','level_2','level_3','conductors_1','series_switches','electromagnet']
export const empty=()=>({v:1,done:[],cp:null})
export function clean(data){
 if(data?.v!==1||!Array.isArray(data.done)||data.done.some(k=>!ids.includes(k)))throw Error('Invalid progress')
 const cp=data.cp
 if(cp!==null&&(!ids.slice(0,3).includes(cp?.id)||typeof cp.active!=='boolean'||![cp.x,cp.y].every(n=>Number.isFinite(n)&&Math.abs(n)<=10000)))throw Error('Invalid checkpoint')
 return {v:1,done:ids.filter(id=>data.done.includes(id)),cp:cp&&{id:cp.id,active:cp.active,x:cp.x,y:cp.y}}
}
export const same=(a,b)=>JSON.stringify(clean(a))===JSON.stringify(clean(b))
export function combine(a,b,which){
 if(a.cp&&b.cp&&JSON.stringify(clean(a).cp)!==JSON.stringify(clean(b).cp)&&!['a','b'].includes(which))throw Error('Choose a checkpoint')
 return clean({v:1,done:a.done.concat(b.done),cp:which==='b'?b.cp:a.cp||b.cp})
}
