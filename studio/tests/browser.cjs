const {spawn}=require('child_process'),fs=require('fs'),path=require('path');
process.chdir(path.resolve(__dirname,'../../builds/studio'));
const server=spawn("python",["-m","http.server","18762","--bind","127.0.0.1"],{cwd:"campaign-public",windowsHide:true});
server.stderr.on('data',d=>{if(d.toString().includes('404')) console.log(String(d))})
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{await sleep(900);
const base="http://127.0.0.1:18762/";
const browser=spawn(process.env.ProgramFiles+"/Google/Chrome/Application/chrome.exe",["--headless=new","--no-first-run","--disable-background-networking","--user-data-dir="+process.cwd()+"/browser-check","--enable-unsafe-swiftshader","--remote-debugging-port=18763","--window-size=1280,900",base+"en/"],{windowsHide:true});
try{
for(let n=0;n<40;n++){await sleep(750);try{if((await (await fetch("http://127.0.0.1:18763/json/list")).json()).some(p=>p.url.includes("18762")))break}catch{}}
const page=(await (await fetch('http://127.0.0.1:18763/json/list')).json()).find(p=>p.url.includes('18762'));
const socket=new WebSocket(page.webSocketDebuggerUrl);
await new Promise(r=>socket.onopen=r);
let id=0,req=new Map();
const send=(method,params={})=>new Promise(r=>{req.set(++id,r);socket.send(JSON.stringify({method,params,id}))});
socket.onmessage=({data})=>{const m=JSON.parse(data);if(m.id){req.get(m.id)(m.result);req.delete(m.id)}
if(m.method==='Log.entryAdded'&&m.params.entry.level==='error')console.log(m.params.entry.text.slice(0,180));if(m.method==='Runtime.exceptionThrown')console.log(m.params.exceptionDetails.exception?.description?.slice(0,500));
if(m.method==="Runtime.consoleAPICalled")console.log(String(m.params.args[0].value).slice(0,280))};
await send('Runtime.enable');await send('Log.enable');await send('Network.enable');await send('Network.setCacheDisabled',{cacheDisabled:true});await send('Page.reload',{ignoreCache:true});await sleep(1000)
const run=async expression=>(await send('Runtime.evaluate',{expression,returnByValue:true})).result.value
const shot=async name=>{for(let i=0;i<30;i++){if(await run("Array.from(document.images).every(i=>i.complete)"))break;await sleep(300)}await sleep(900);fs.writeFileSync(name+'.jpg',Buffer.from((await send('Page.captureScreenshot',{format:'jpeg',quality:88})).data,'base64'));console.log(name,await run('[document.documentElement.scrollWidth,innerWidth,document.body.innerText.slice(0,110)]'))}
const size=(width,height,mobile=false)=>send('Emulation.setDeviceMetricsOverride',{width,height,mobile,deviceScaleFactor:1});
await size(1280,1030)
await shot('desktop')
if(await run("performance.getEntriesByType('resource').some(r=>r.name.includes('/game/'))"))throw Error("Unexpected game download")
for(let i=0;i<25;i++){if(await run('!!document.querySelector("#signin").onclick'))break;await sleep(500)}
await run('document.querySelector("#signin").click()')
await sleep(500)
console.log("Sign-in dialog",await run('document.querySelector("dialog").innerText'))
await run('document.querySelector("dialog").close()')
await size(390,844,true)
await run('document.querySelector(".lang").click()')
await sleep(900)
await shot('mobile')
if(process.argv.includes('play')){
await size(390,844,true)
for(let l of ['en','ar']){
await send("Page.navigate",{url:base+l+"/play/abqareno/?from=games"})
await sleep(4000)
for(let i=0;i<45;i++){if(await run('document.querySelector("#loading")?.hidden || document.querySelector("#loading button")?.hidden===false'))break;await sleep(1000)}
if(!await run('document.querySelector("#loading")?.hidden'))throw Error("Launch failed")
await sleep(6000)
const landscape="document.querySelector('#game-view').contentWindow.innerWidth>document.querySelector('#game-view').contentWindow.innerHeight && !document.querySelector('#rotate-gate')"
if(!await run(landscape))throw Error("Portrait phone did not auto-start in landscape")
await shot('portrait-'+l)
await size(844,390,true)
await sleep(1200)
if(!await run(landscape))throw Error("Game lost landscape after resize")
await shot('game-'+l)
await size(390,844,true)
if(!await run('document.querySelector("#loading")?.hidden'))throw Error("Launch failed")
if(!await run("performance.getEntriesByType('resource').some(r=>r.name.endsWith('.gzip.chunk') && r.transferSize>0)"))throw Error("No compressed game assets loaded")
console.log("Save",await run('studioSave.read()'))
if(l==='en'){
 await run("studioSave.write({v:1,done:['level_1'],cp:null})")
}else{
 if(!await run("JSON.parse(studioSave.read()).done.includes('level_1')"))throw Error("Guest restore failed")
 await run("studioSave.write({v:1,done:[],cp:null})")
}
}}
socket.close()
}finally{browser.kill();server.kill()}})();
