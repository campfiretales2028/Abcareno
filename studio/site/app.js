import {connect,t} from './account.js'
const q=s=>document.querySelector(s)
q('#menu').onclick=()=>q('#menu').setAttribute('aria-expanded',q('nav').classList.toggle('open'))
const link=q('[data-language]')
link.onclick=()=>{try{localStorage.setItem('language',link.dataset.language)}catch{}}
const sky=q('.motion')
if(sky){
 for(let n=0;n<42;n++){
  const star=document.createElement('i')
  star.style.cssText='top:'+((n*37)%74)+'%;left:'+((n*71)%100)+'%;animation-delay:-'+n*.61+'s'
  if(Math.abs((n*71)%100-50)>21)sky.append(star)
 }
 new IntersectionObserver(([e])=>sky.classList.toggle('paused',!e.isIntersecting)).observe(sky)
}
const config=await connect()
const contact=q('[data-contact]')
if(contact&&/^[\w.+-]+@[\w.-]+\.[a-z]+$/i.test(config.contact)){
 contact.href='mailto:'+config.contact
 contact.textContent=config.contact
}
const slot=q('#ad'),ads=config.ads
if(slot&&ads?.approved===true&&/^ca-pub-\d{16}$/.test(ads.client)&&/^\d+$/.test(ads.slot)){
 // Only a reviewed consent platform may signal permission. Default to no requests.
 window.addEventListener('studio-ad-consent',event=>{
  if(event.detail!==true||slot.childElementCount)return
  slot.hidden=false
  slot.textContent=t('Advertisement','إعلان')
  const unit=document.createElement('ins')
  unit.className='adsbygoogle'
  unit.style.display='block'
  Object.assign(unit.dataset,{adClient:ads.client,adSlot:ads.slot,adFormat:'auto',fullWidthResponsive:'true'})
  slot.append(unit)
  const script=document.createElement('script')
  script.async=true
  script.crossOrigin='anonymous'
  script.src='https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client='+ads.client
  script.onerror=()=>slot.hidden=true
  script.onload=()=>{(window.adsbygoogle=window.adsbygoogle||[]).push({})}
  document.head.append(script)
 })
}
