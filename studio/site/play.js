import {connect,t,lang} from './account.js'
const loading=document.querySelector('#loading'), message=loading.querySelector('span'), retry=loading.querySelector('button')
const from=new URLSearchParams(location.search).get('from')
if(['games','games/abqareno'].includes(from))document.querySelector('#back').href='/'+lang+'/'+from+'/'
const player=document.querySelector('.player'),expand=document.querySelector('#expand')
const root=document.documentElement
const fullscreen=()=>document.fullscreenElement||document.webkitFullscreenElement
expand.hidden=!(root.requestFullscreen||root.webkitRequestFullscreen)
async function lockLandscape(){
 try{await screen.orientation?.lock?.('landscape')}catch{/* CSS handles unsupported locks. */}
}
expand.onclick=async()=>{
 try{
  if(fullscreen()){
   if(document.exitFullscreen)await document.exitFullscreen()
   else document.webkitExitFullscreen()
  }else{
   if(root.requestFullscreen)await root.requestFullscreen({navigationUI:'hide'})
   else root.webkitRequestFullscreen()
   await lockLandscape()
  }
 }catch{/* Fullscreen is optional. */}
}
if(matchMedia('(pointer:coarse)').matches)lockLandscape()
const frame=document.querySelector('#game-view')
const base='/game/'+lang+'/'
let build
async function manifest(){
 const response=await fetch(base+'manifest.json',{cache:'no-store',signal:AbortSignal.timeout(15000)})
 if(!response.ok)throw Error('Could not load game manifest')
 const info=await response.json()
 if(!/^[a-f0-9]{20}$/.test(info.version))throw Error('Invalid build version')
 return info
}
addEventListener('pageshow',async event=>{
 if(!event.persisted||!build)return
 try{if((await manifest()).version!==build)location.reload()}catch{/* Keep a working offline session. */}
})
async function startEngine(config,data){
 // The inner viewport stays landscape, so touch coordinates match the rotated view.
 const win=frame.contentWindow,doc=frame.contentDocument
 win.studioSave=window.studioSave
 doc.documentElement.lang=lang
 doc.body.style.cssText='margin:0;overflow:hidden;background:#020716'
 const canvas=doc.createElement('canvas')
 canvas.id='canvas'
 canvas.tabIndex=0
 canvas.setAttribute('aria-label',frame.title)
 canvas.style.cssText='display:block;width:100vw;height:100vh;touch-action:none;outline:0'
 doc.body.append(canvas)
 const script=doc.createElement('script')
 script.src=config.executable+'.js'
 await new Promise((resolve,reject)=>{script.onload=resolve;script.onerror=reject;doc.head.append(script)})
 const original=win.fetch
 win.fetch=(url,opt)=>{
  const u=new URL(url.url||url,location.href)
  const blob=u.origin===location.origin&&data[u.pathname]
  return blob?Promise.resolve(new win.Response(blob,{headers:{'Content-Length':blob.size}})):original.call(win,url,opt)
 }
 try{
  await new win.Engine({...config,canvas,canvasResizePolicy:2}).startGame()
  loading.hidden=true
  canvas.focus()
 }finally{win.fetch=original}
}
retry.onclick=()=>location.reload()
const get=window.fetch.bind(window)
const cacheKey='studio:loaded:'+lang
let refresh=true
async function file(url){
 const request=cache=>get(url,{cache,signal:AbortSignal.timeout(90000)})
 let response=await request(refresh?'reload':'default')
 if(response.status===204)response=await request('no-store')
 if(!response.ok)throw Error(url)
 return response
}
async function play(){
 message.textContent=t('Preparing your adventure…','بنجهّز المغامرة…')
 const session=connect(document.querySelector('#sync'))
 const {files,config,language,version}=await manifest()
 build=version
 try{refresh=localStorage.getItem(cacheKey)!==version}catch{}
 player.dataset.version=build
 if(language!==lang)throw Error('Wrong game language')
 const total=Object.values(files).flat().reduce((n,x)=>n+x[1],0)
 let loaded=0
 const data={}
 await Promise.all(Object.entries(files).map(async ([name,parts])=>{
  const blobs=[]
  for(const [hash,size,compressedSize] of parts){
   const compressed=compressedSize!==undefined
   const response=await file('/game/blobs/'+hash+(compressed?'.gzip.chunk':'.chunk'))
   let bytes=await response.arrayBuffer()
   // A server with Content-Encoding: gzip may already have decoded the payload.
   if(compressed && bytes.byteLength===compressedSize && new Uint8Array(bytes)[0]===0x1f && new Uint8Array(bytes)[1]===0x8b){
    const stream=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))
    bytes=await new Response(stream).arrayBuffer()
   }
   if(!bytes.byteLength)throw Error('Empty '+response.url+' '+response.status+' '+response.headers.get('Content-Length')+' '+response.headers.get('Content-Type'))
   const digest=new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))
   if(size!==bytes.byteLength||Array.from(digest,x=>x.toString(16).padStart(2,'0')).join('')!==hash)throw Error('Invalid game chunk for '+name)
   blobs.push(bytes)
   loaded+=size
   loading.querySelector('progress').value=100*loaded/total
   message.textContent=t('Loading ','جاري التحميل ')+Math.floor(100*loaded/total)+'%'
  }
  data[name.replace('index',config.executable)]=new Blob(blobs,{type:name.endsWith('wasm')?'application/wasm':'application/octet-stream'})
 }))
 await session
 message.textContent=t('Starting the game…','بنبدأ اللعبة…')
 await startEngine(config,data)
 try{localStorage.setItem(cacheKey,version)}catch{}

}
play().catch(error=>{
 console.error(String(error))
 message.textContent=t('Couldn’t start the game. Check your connection and WebGL support.','اللعبة ما اشتغلتش. اتأكد من الاتصال ودعم المتصفح لـ WebGL.')
 retry.hidden=false
})
