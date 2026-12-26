import {connect,t,lang} from './account.js'
const loading=document.querySelector('#loading'), message=loading.querySelector('span'), retry=loading.querySelector('button')
const from=new URLSearchParams(location.search).get('from')
if(['games','games/abqareno'].includes(from))document.querySelector('#back').href='/'+lang+'/'+from+'/'
const player=document.querySelector('.player'),expand=document.querySelector('#expand')
expand.hidden=!document.fullscreenEnabled
expand.onclick=()=>document.fullscreenElement?document.exitFullscreen():player.requestFullscreen()
retry.onclick=()=>location.reload()
const base='/game/'+lang+'/'
const get=window.fetch.bind(window)
async function file(url){
 const response=await get(url,{signal:AbortSignal.timeout(90000)})
 if(!response.ok)throw Error(url)
 return response
}
async function play(){
 message.textContent=t('Preparing your adventure…','بنجهّز المغامرة…')
 const session=connect(document.querySelector('#sync'))
 const {files,config,language}=await (await file(base+'manifest.json')).json()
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
  data[base+name]=new Blob(blobs,{type:name.endsWith('wasm')?'application/wasm':'application/octet-stream'})
 }))
 await session
 message.textContent=t('Starting the game…','بنبدأ اللعبة…')
 const script=document.createElement('script')
 script.src=base+'index.js'
 await new Promise((resolve,reject)=>{script.onload=resolve;script.onerror=reject;document.head.append(script)})
 const original=window.fetch
 window.fetch=(url,opt)=>{
  const u=new URL(url.url||url,location.href)
  const blob=u.origin===location.origin&&data[u.pathname]
  return blob?Promise.resolve(new Response(blob,{headers:{'Content-Length':blob.size}})):get(url,opt)
 }
 try{
  const canvas=document.querySelector('canvas')
  await new Engine({...config,canvas,canvasResizePolicy:1}).startGame()
  loading.hidden=true
  canvas.focus()
 }finally{window.fetch=original}
}
play().catch(error=>{
 console.error(String(error))
 message.textContent=t('Couldn’t start the game. Check your connection and WebGL support.','اللعبة ما اشتغلتش. اتأكد من الاتصال ودعم المتصفح لـ WebGL.')
 retry.hidden=false
})
