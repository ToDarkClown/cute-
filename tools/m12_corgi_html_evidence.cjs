// Open the owner's two unchanged local HTML files in separate headless Edge sessions.
// Capture only the HTML's original DOM/canvas. No Godot, external requests or browser profile.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),cp=require('node:child_process'),{pathToFileURL}=require('node:url');
(async()=>{const root=path.resolve(__dirname,'..'), target=path.join(root,'design/garden-guard/m12/evidence/corgi');
fs.mkdirSync(target,{recursive:true});const tmp=path.join(root,'tmp/checks/m12-html-'+Date.now());fs.mkdirSync(tmp,{recursive:true});
const delay=ms=>new Promise(r=>setTimeout(r,ms));
for(const name of ['guard-af-preview','guard-f1-combat']){
 const profile=path.join(tmp,name),html=path.join(root,'design/garden-guard',name,'index.html');
 const edge=cp.spawn('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',['--headless=new','--disable-gpu','--disable-extensions','--disable-background-networking','--no-first-run','--remote-debugging-port=0','--user-data-dir='+profile,'--window-size=1120,900','--hide-scrollbars',pathToFileURL(html).href],{stdio:'ignore',windowsHide:true});
 let ws; try{let file=path.join(profile,'DevToolsActivePort');for(let i=0;!fs.existsSync(file)&&i<80;i++)await delay(100);const port=fs.readFileSync(file,'utf8').split('\n')[0];
 let targets=await (await fetch('http://127.0.0.1:'+port+'/json/list')).json();const page=targets.find(x=>x.type==='page'&&x.url.includes(name));if(!page)throw Error('local page missing');
 ws=new WebSocket(page.webSocketDebuggerUrl);await new Promise((r,j)=>{ws.onopen=r;ws.onerror=j;});const queue=new Map();let seq=0;ws.onmessage=e=>{const v=JSON.parse(e.data);if(queue.has(v.id)){queue.get(v.id)(v);queue.delete(v.id);}};
 const call=(method,params={})=>new Promise((r,j)=>{const id=++seq;queue.set(id,v=>v.error?j(Error(JSON.stringify(v.error))):r(v.result));ws.send(JSON.stringify({id,method,params}));});
 const evaluate=async e=>(await call('Runtime.evaluate',{expression:e,returnByValue:true,awaitPromise:true})).result.value;
 let ready=false;for(let i=0;i<100;i++){ready=await evaluate(name==='guard-f1-combat'?"document.querySelector('#dots').children.length===12 && document.querySelector('#title').textContent.length>2":"document.querySelector('#keys').children.length>1");if(ready)break;await delay(100);}if(!ready)throw Error('HTML canvas did not finish loading');
 const capture=async suffix=>fs.writeFileSync(path.join(target,name+suffix+'.png'),Buffer.from((await call('Page.captureScreenshot',{format:'png'})).data,'base64'));
 if(name==='guard-f1-combat'){for(const [index,label]of [[0,''],[1,'-paw'],[2,'-bump']]){await evaluate("document.querySelectorAll('#dots button')["+index+"].click()");await delay(150);await capture(label);}}else await capture('');
 await call('Browser.close').catch(()=>{});
 }finally{ws?.close();if(edge.exitCode===null)edge.kill();}
}})().catch(e=>{console.error(e);process.exitCode=1;});