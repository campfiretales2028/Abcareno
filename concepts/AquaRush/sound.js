const sound=(()=>{
  const ctx=window.AudioContext?new AudioContext():null
  const levels={water:.18,shell:1.7,boost:.5,shield:.65,sting:6,rock:.95,finish:.43}
  const clips={},button=document.querySelector('#audio')
  if(!ctx){button.hidden=true;return {play(){},race(){}}}
  const master=ctx.createGain(),limiter=ctx.createDynamicsCompressor()
  master.connect(limiter).connect(ctx.destination)
  let muted=false,racing=false,loop
  function play(key,rate=1){
    if(!clips[key]||muted||ctx.state!=='running')return
    const src=ctx.createBufferSource(),vol=ctx.createGain()
    src.buffer=clips[key];src.playbackRate.value=rate;vol.gain.value=levels[key]
    src.loop=key==='water'
    src.connect(vol).connect(master);src.start()
    return src
  }
  function update(){
    if(racing&&!muted&&!loop)loop=play('water')
    if((!racing||muted)&&loop){loop.stop();loop=null}
  }
  for(const k of Object.keys(levels)){
    fetch(k+'.mp3').then(r=>r.arrayBuffer()).then(buf=>ctx.decodeAudioData(buf))
      .then(clip=>{clips[k]=clip;update()}).catch(()=>console.warn('Missing sound',k))
  }
  function unlock(){if(ctx.state!=='running')ctx.resume().then(update)}
  addEventListener('pointerdown',unlock,true);addEventListener('keydown',unlock,true)
  button.onclick=()=>{
    muted=!muted;master.gain.value=muted?0:1
    button.textContent=muted?'Off':'SFX'
    button.ariaLabel=muted?'Enable sound':'Mute sound'
    update();if(!muted)play('shell')
  }
  return {play,race(on){racing=on;update()}}
})()
