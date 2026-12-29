'use strict'
const $=s=>document.querySelector(s), c=$('canvas').getContext('2d')
const reef=new Image(),fish=new Image()
reef.src='reef.png';fish.src='fish.png'
const rects=[[40,100,350,236],[420,118,432,220],[880,97,342,256],[22,493,392,270],[422,536,414,168],[846,505,387,230],[67,910,318,244],[463,907,310,254],[850,891,377,295]]
const tau=2*Math.PI,clamp=(x,l,h)=>Math.max(l,Math.min(x,h))
const finish=21600,keys=new Set()
let mode='title',player,pack,clock=0,objects,notice='',until=0,rank=1,best=0
try{best=Number(localStorage.getItem('aqua.arch.best'))||0}catch{}
function course(){
  const items=[]
  const add=(type,s,y)=>items.push({type,x:s*300,y})
  // Positions are in seconds at cruising speed. Trails show the next turn.
  const trail=(s,a,b,n=6)=>{for(let i=0;i<n;i++)add('shell',s+i*.32,a+(b-a)*i/(n-1))}
  trail(1,335,335);trail(4,335,205);trail(7,205,365)
  add('gate',10,365)
  for(const [s,y] of [[14,370],[18,202],[22,460],[26,305],[30,160],[30,495]]){
    add('jelly',s,y)
  }
  trail(12,330,180);trail(16,208,400);trail(20,400,235)
  trail(24,228,465);trail(28,440,326);add('gate',31,326)
  // Low route is rich in shells. The upper current is faster but guarded.
  for(const s of [35,38,41,44]){
    add('jelly',s,305)
    trail(s-1,460,460)
  }
  add('gate',35,152);add('jelly',38,152);add('gate',40,152);add('gate',44,152)
  trail(46,395,230);add('jelly',48,425)
  for(const [s,y] of [[51,180],[54,430],[57,290],[60,465],[63,215]]){
    add('jelly',s,y);trail(s-1.8,335,y>325?172:475)
  }
  trail(64,464,325);add('jelly',67,323);add('gate',67.6,323)
  trail(69,325,325)
  return items.sort((a,b)=>a.x-b.x)
}
function start(){
  keys.clear();objects=course();clock=0;rank=1;mode='race';notice='';until=0
  player={x:0,y:335,v:0,boost:0,shield:0,slow:0,bc:0,sc:0,shells:0}
  pack=[334,324,319,310,307,304,294].map((speed,i)=>({
    x:-60*(i%3),y:[155,480,220,405,285,535,110][i],speed,id:i+1
  }))
  $('#panel').hidden=true;$('#pad').hidden=false
}
function panel(paused){
  mode=paused?'pause':'finish';keys.clear()
  $('#pad').hidden=true;$('#panel').hidden=false
  $('h1').innerHTML=paused?'TIME <b>OUT</b>':rank===1?'YOU <b>WIN</b>':'FINISH'
  $('h2').textContent=paused?'Coral Arch Sprint':'Place '+rank+' of 8'
  $('p').innerHTML=paused?'↑ ↓ Swim　 ·　Space Boost　 ·　S Shield<br>Each ten shells cut two seconds off boost recharge.':
    clock.toFixed(2)+' s　 ·　'+player.shells+' shells<br>Personal best　'+best.toFixed(2)+' s'
  $('#go').textContent=paused?'Resume':'Race again'
  $('#again').hidden=!paused
}
function resume(){mode='race';$('#panel').hidden=true;$('#pad').hidden=false}
$('#go').onclick=()=>mode==='pause'?resume():start()
$('#again').onclick=start
$('#pause').onclick=()=>panel(true)
function act(k){
  if(mode!=='race')return
  if(k==='boost'&&player.bc<=0){player.boost=1.65;player.bc=9}
  if(k==='guard'&&player.sc<=0){player.shield=2.4;player.sc=12}
}
for(const k of ['up','down','guard','boost']){
  const b=$('#'+k)
  b.onpointerdown=e=>{b.setPointerCapture(e.pointerId);keys.add(k);act(k)}
  b.onlostpointercapture=()=>keys.delete(k)
}
const mapping={ArrowUp:'up',KeyW:'up',ArrowDown:'down',Space:'boost',KeyS:'guard',ShiftLeft:'guard'}
onkeydown=e=>{
  if(e.repeat)return
  if(e.code==='Escape'){if(mode==='race')panel(true);else if(mode==='pause')resume()}
  if(mode!=='race'||!mapping[e.code])return
  e.preventDefault();keys.add(mapping[e.code]);act(mapping[e.code])
}
onkeyup=e=>keys.delete(mapping[e.code])
onblur=()=>{if(mode==='race')panel(true)}
function depth(o){return o.y+(o.type==='jelly'?23*Math.sin(clock*2+o.x):0)}
function say(text){notice=text;until=clock+1}
function step(dt){
  const p=player;clock+=dt
  for(const k of ['boost','shield','bc','sc','slow'])p[k]=Math.max(0,p[k]-dt)
  p.v+=((Number(keys.has('down'))-Number(keys.has('up')))*350-p.v)*(1-Math.exp(-14*dt))
  p.y=clamp(p.y+p.v*dt,105,531)
  p.x+=300*dt*(p.boost?1.55:1)*(p.slow?.42:1)
  for(const o of objects){
    if(o.x>p.x+65)break
    if(o.used||o.x<p.x-70)continue
    const jelly=o.type==='jelly'
    if(Math.abs(o.x-p.x)>(jelly?60:38)||Math.abs(depth(o)-p.y)>(jelly?57:o.type==='gate'?73:42))continue
    o.used=true
    if(jelly){
      if(p.shield)say('Shield block!')
      else{p.slow=1.15;p.boost=0;say('Stung!')}
    }else if(o.type==='gate'){p.boost=Math.min(3,p.boost+1.55);say('Current boost!')}
    else if(++p.shells%10===0){p.bc=Math.max(0,p.bc-2);say('Boost recharge −2s')}
  }
  for(const f of pack){
    f.x+=dt*(f.speed+25*Math.sin(clock*1.2+f.id*3))
    const risk=objects.find(o=>o.type==='jelly'&&o.x>f.x-50&&o.x<f.x+330&&Math.abs(depth(o)-f.y)<87)
    const aim=risk?(depth(risk)<320?465:160):318+192*Math.sin(clock*.7+f.id*4)
    f.y+=clamp(aim-f.y,-176*dt,176*dt)
  }
  rank=1+pack.filter(f=>f.x>p.x).length
  if(p.x>=finish){
    best=best?Math.min(best,clock):clock
    try{localStorage.setItem('aqua.arch.best',best)}catch{}
    panel(false)
  }
}
function circle(x,y,r,color){
  c.fillStyle=color;c.beginPath();c.arc(x,y,r,0,tau);c.fill()
}
function sprite(i,x,y,w,angle=0){
  if(!fish.naturalWidth)return
  const rect=rects[i],h=w*rect[3]/rect[2]
  c.save();c.translate(x,y);c.rotate(angle)
  c.drawImage(fish,...rect,-w/2,-h/2,w,h);c.restore()
}
function racer(i,x,y,w,t,angle=0,fast=false){
  if(x<-140||x>1360)return
  if(fast){
    const g=c.createLinearGradient(x-300,0,x,0)
    g.addColorStop(0,'#66ffff00');g.addColorStop(1,'white')
    c.strokeStyle=g;c.lineWidth=7;c.shadowColor='#43ffff';c.shadowBlur=12
    for(const offset of [-15,15]){
      c.beginPath();c.moveTo(x-300,y+offset);c.quadraticCurveTo(x-155,y+offset+Math.sin(t*10)*24,x,y+offset);c.stroke()
    }
    c.shadowBlur=0
  }
  for(let j=0;j<9;j++){
    const d=(t*150+j*29)%148
    circle(x-w*.41-d,y+Math.sin(j*5+d*.07)*12-d*.08,1+j%4,'#c1f9ff9e')
  }
  sprite(i,x,y+3*Math.sin(t*7+i),w,angle+.045*Math.sin(t*10+i))
}
function shell(x,y){
  c.save();c.translate(x,y);c.shadowColor='#ffcf20';c.shadowBlur=8
  for(let j=-2;j<=2;j++){
    c.save();c.translate(0,10);c.rotate(j*.42)
    c.fillStyle='#ffbd18';c.strokeStyle='#fff6a1';c.lineWidth=1.6
    c.beginPath();c.ellipse(0,-10,5,12,0,0,tau);c.fill();c.stroke();c.restore()
  }
  c.restore()
}
function gate(x,y){
  c.save();c.translate(x,y);c.shadowColor='#00ffd0';c.shadowBlur=19
  for(const dx of [-18,16]){
    c.beginPath();c.moveTo(dx-14,-48);c.lineTo(dx+14,0);c.lineTo(dx-14,48)
    c.lineWidth=19;c.strokeStyle='#00ffc4';c.stroke()
    c.lineWidth=6;c.strokeStyle='#eeffff';c.stroke()
  }
  c.restore()
}
function box(x,y,w,h){
  c.beginPath();c.roundRect(x,y,w,h,h/2);c.fillStyle='#021c4bef';c.fill()
  c.strokeStyle='#dcfcff';c.lineWidth=3;c.stroke()
}
function text(s,x,y,size){
  c.font='900 '+size+'px system-ui';c.textAlign='center';c.fillStyle='white';c.fillText(s,x,y)
}
function draw(t){
  c.clearRect(0,0,1200,675)
  const p=player,cam=p?p.x-340:t*75
  const shift=(cam*.18+2400)%2400
  for(let i=-1;i<3;i++){
    c.save();c.translate(i*1200-shift,0)
    if(i%2){c.translate(1200,0);c.scale(-1,1)}
    if(reef.naturalWidth)c.drawImage(reef,0,0,1201,675)
    c.restore()
  }
  for(let j=0;j<52;j++)circle((j*197+1200-(cam*.38%1200))%1200,675-((t*30+j*93)%675),1+j%4,'#a2faff73')
  if(mode!=='race'){
    racer(1,970,175,295,t);racer(2,1030,468,185,t);racer(0,822,322,315,t,-.12,true)
    for(let j=0;j<4;j++)shell(997+j*54,312-j*13)
    return
  }
  const end=finish-cam
  if(end<1250)for(let y=75;y<600;y+=24)for(let i=0;i<2;i++){
    c.fillStyle=((y-75)/24+i)%2?'#09304b':'white';c.fillRect(end+24*i,y,24,24)
  }
  for(const o of objects){
    const x=o.x-cam,y=depth(o)
    if(o.used||x<-100||x>1320)continue
    if(o.type==='shell')shell(x,y)
    else if(o.type==='gate')gate(x,y)
    else sprite(8,x-12,y,136,.07*Math.sin(t*3))
  }
  for(const f of pack)racer(f.id,f.x-cam,f.y,f.id===1||f.id===4?145:98,t)
  if(p.shield){circle(340,p.y,77,'#a681ff66');c.strokeStyle='#eccaff';c.lineWidth=6;c.stroke()}
  racer(0,340,p.y,132,t,p.v*.00068,!!p.boost)
  text('▼',340,p.y-54,28)
  if(p.slow){c.fillStyle='#ff117b33';c.fillRect(0,0,1200,675)}
  box(20,16,146,54);text(rank+' / 8',93,54,36)
  box(26,76,114,40);shell(53,96);text(p.shells,100,105,24)
  box(278,33,613,16);const x=286+597*p.x/finish
  c.fillStyle='#3bf7e1';c.fillRect(286,37,x-286,8)
  circle(x,41,13,'white');circle(x,41,10,'#ff8224')
  box(955,18,138,48);text(clock.toFixed(1)+' s',1024,51,24)
  $('#boost').textContent=p.bc?p.bc.toFixed(1):'Boost'
  $('#guard').textContent=p.sc?Math.ceil(p.sc):'Shield'
  const tip=clock<until?notice:p.x<1050?'Follow the shells ↑ ↓':p.x>2100&&p.x<2950?'Swim through the arrows':p.x>3300&&p.x<4150?'Dodge or shield':p.x>9300&&p.x<10500?'High for speed • Low for shells':p.x>19100&&p.x<20000?'Shield for the final gate':''
  $('#tip').hidden=!tip;$('#tip').textContent=tip
}
let previous=performance.now()
function loop(now){
  let dt=Math.min(.1,(now-previous)/1000);previous=now
  while(mode==='race'&&dt>0){step(Math.min(dt,1/60));dt-=1/60}
  draw(now/1000);requestAnimationFrame(loop)
}
$('#go').disabled=true
Promise.all([reef.decode(),fish.decode()]).then(()=>{
  $('#go').disabled=false
  previous=performance.now()
  requestAnimationFrame(loop)
}).catch(()=>{$('p').textContent='Could not load the reef. Refresh to try again.'})
