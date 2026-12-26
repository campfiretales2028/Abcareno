import {clean,combine,empty,same,ids} from './save.js'
export const lang=document.documentElement.lang
export const t=(en,ar)=>lang==='ar'?ar:en
const modal=document.querySelector('#modal'),signin=document.querySelector('#signin'),toast=document.querySelector('#toast')
const guest='abqareno:guest',cancel=t('Cancel','إلغاء'),offline=t('Saved locally · Sync pending','حفظ محلي · في انتظار المزامنة')
let sync,key=guest,record,auth,A,F,db,ref,writing=false,paused=false,timer
function status(text){
 if(sync)sync.textContent=text
 else{toast.hidden=false;toast.textContent=text;clearTimeout(timer);timer=setTimeout(()=>toast.hidden=true,4500)}
}
function ask(title,body,buttons){
 return new Promise(resolve=>{
  modal.replaceChildren()
  const heading=document.createElement('h2'),p=document.createElement('p')
  heading.id='heading';heading.textContent=title;p.textContent=body;modal.append(heading,p)
  modal.returnValue=''
  modal.onclose=()=>resolve(modal.returnValue)
  for(const [value,label] of Object.entries(buttons)){
   const b=document.createElement('button')
   b.textContent=label;b.onclick=()=>modal.close(value);modal.append(b)
  }
  modal.showModal()
 })
}
function read(k){
 try{
  const r=JSON.parse(localStorage.getItem(k))
  if(r)return {...r,data:clean(r.data)}
 }catch{status(t('Cannot read this save','تعذّر فتح الحفظ'))}
 return null
}
function persist(){
 try{localStorage.setItem(key,JSON.stringify(record));return true}
 catch{status(t('Storage unavailable · Session only','التخزين غير متاح · جلسة مؤقتة'));return false}
}
const fresh=()=>({data:empty(),rev:0,dirty:false})
function describe(data){
 const levels=t(['Ramp','Momentum','Buoyancy','Conductors','Switches','Magnet'],['المنحدر','الحركة','الطفو','الموصلات','المفاتيح','المغناطيس'])
 return data.done.length+'/6 · '+(data.cp?levels[ids.indexOf(data.cp.id)]+(data.cp.active?' ('+Math.round(data.cp.x)+')':''):t('No checkpoint','بدون نقطة متابعة'))
}
async function choose(a,b){
 const local=t('This device','الجهاز'),cloud=t('Cloud','السحابة')
 const detail=local+' — '+describe(a)+'\n'+cloud+' — '+describe(b)
 const result=await ask(t('Choose progress','اختار التقدّم'),detail,{local,cloud,merge:t('Combine completed levels','دمج المراحل المكتملة'),cancel})
 if(result==='local')return a
 if(result==='cloud')return b
 if(result!=='merge')return null
 let pick
 if(a.cp&&b.cp&&JSON.stringify(a.cp)!==JSON.stringify(b.cp)){
  pick=await ask(t('Keep which checkpoint?','نحتفظ بأنهي نقطة؟'),detail,{a:local,b:cloud,cancel})
  if(!['a','b'].includes(pick))return null
 }
 return combine(a,b,pick)
}
function owner(){return auth?.currentUser&&key==='abqareno:'+auth.currentUser.uid}
async function push(){
 if(!owner()||writing||paused||!record.dirty)return
 writing=true
 try{
  while(record.dirty&&owner()){
   const before=record
   await F.runTransaction(db,async tx=>{
    const snap=await tx.get(ref)
    if((snap.data()?.rev??0)!==before.rev)throw Error('conflict')
    tx.set(ref,{...before.data,rev:before.rev+1})
   })
   if(!owner())return
   record={...record,rev:before.rev+1,dirty:record!==before}
   persist()
  }
  status(t('Synced','تمت المزامنة'))
 }catch(e){
  paused=e.message==='conflict'
  status(paused?t('Save conflict · Reopen to choose','تعارض · افتح تاني للاختيار'):offline)
 }finally{writing=false}
}
const timeout=p=>Promise.race([p,new Promise((_,reject)=>setTimeout(()=>reject(Error('offline')),7000))])
async function enter(user,includeGuest){
 key='abqareno:'+user.uid
 const cached=read(key)
 ref=F.doc(db,'saves',user.uid)
 record=cached||fresh()
 let snap
 try{snap=await timeout(F.getDocFromServer(ref))}
 catch{if(includeGuest){await A.signOut(auth);localStorage.removeItem('studio-account');key=guest;record=read(key)||fresh();status(t('Sync unavailable. Try signing in again.','المزامنة مش متاحة، حاول تسجل تاني.'))}else status(offline);return}
 const remote=snap.exists()?clean(snap.data()):empty()
 const rev=snap.data()?.rev??0
 let next=remote
 if(cached?.dirty&&!same(cached.data,remote)){
  next=cached.rev===rev?cached.data:await choose(cached.data,remote)
 }
 const local=read(guest)?.data
 if(next&&includeGuest&&local&&!same(local,empty())&&!same(next,local)){
  next=!rev&&same(next,empty())?local:await choose(local,next)
 }
 if(!next){
  await A.signOut(auth);localStorage.removeItem('studio-account')
  key=guest;record=read(key)||fresh()
  status(t('Guest · No changes','ضيف · بدون تغييرات'))
  return
 }
 record={data:next,rev,dirty:!same(next,remote)}
 persist()
 if(record.dirty)push()
 else if(sync)status(t('Synced','تمت المزامنة'))
}
async function account(){
 if(!auth)return ask(t('Play as a guest','العب كضيف'),t('Google sign-in is unavailable in this preview. Progress stays in this browser.','دخول جوجل غير متاح في المعاينة. تقدّمك بيتحفظ على المتصفح ده.'),{ok:t('Continue','متابعة')})
 try{
  if(!auth.currentUser){
   if(await ask(t('Save across devices','احفظ على أكتر من جهاز'),t('Sign in to sync your completed levels and checkpoint. Your guest save stays on this device.','سجّل دخولك لمزامنة المراحل المكتملة ونقطة المتابعة. حفظ الضيف هيفضل على الجهاز ده.'),{yes:t('Continue with Google','متابعة بجوجل'),cancel})!=='yes')return
   const login=await A.signInWithPopup(auth,new A.GoogleAuthProvider())
   localStorage.setItem('studio-account','1');await enter(login.user,true)
   if(owner()){signin.querySelector('span').textContent=t('Account','حسابي');signin.setAttribute('aria-label',signin.textContent)}
   return
  }
  const action=await ask(t('Your account','حسابك'),auth.currentUser.email+'\n'+describe(record.data),{out:t('Sign out','خروج'),del:t('Delete cloud save','مسح الحفظ السحابي'),cancel})
  if(!['del','out'].includes(action))return
  if(action==='del'){
   if(await ask(t('Delete saved progress?','مسح التقدّم؟'),t('Your guest save will remain. This cannot be undone.','حفظ الضيف هيفضل موجود. مش هتقدر ترجع التقدّم ده.'),{cancel,yes:t('Delete','مسح')})!=='yes')return
   await F.runTransaction(db,async tx=>{
    const snap=await tx.get(ref)
    if((snap.data()?.rev??0)!==record.rev)throw Error('conflict')
    tx.delete(ref)
   })
   localStorage.removeItem(key)
  }
  await A.signOut(auth);localStorage.removeItem('studio-account');location.reload()
 }catch{status(t('Couldn’t complete that action. Please try again.','تعذّر إتمام الطلب. جرّب تاني.'))}
}

export async function connect(indicator){
 sync=indicator
 record=read(key)||fresh()
 if(sync)status(t('Guest · Local save','ضيف · حفظ محلي'))
 if(signin)signin.setAttribute('aria-label',signin.textContent)
 let config={}
 try{
  config=await (await fetch('/config.json',{signal:AbortSignal.timeout(4000)})).json()
  if(config.firebase && (signin || localStorage.getItem('studio-account'))){
   const sdk=await timeout(import('./firebase.bundle.js'))
   const app=sdk
   A=sdk;F=sdk
   const project=app.initializeApp(config.firebase)
   const current=A.getAuth(project)
   await timeout(current.authStateReady())
   auth=current;db=F.getFirestore(project)
   if(auth.currentUser){localStorage.setItem('studio-account','1');await enter(auth.currentUser,false)}
   if(signin&&owner()){
    signin.querySelector('span').textContent=t('Account','حسابي')
    signin.setAttribute('aria-label',signin.textContent)
   }
  }
 }catch{status(t('Cloud unavailable','السحابة غير متاحة'))}
 if(signin)signin.onclick=account
 if(sync){
  window.studioSave={
   read:()=>JSON.stringify(record.data),
   write:data=>{
    if(key!==guest&&!owner()){status(t('Account changed · Reload','الحساب اتغيّر · افتح تاني'));return}
    record={...record,data:clean(data),dirty:key!==guest}
    if(persist()&&record.dirty)status(offline)
    push()
   }
  }
 }
 addEventListener('online',push)
 return config
}
