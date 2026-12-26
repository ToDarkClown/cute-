/* Read, do not edit, the approved A4.1 prototype bank / exact random mutation and geometry checks.
   Produces JSON over stdout (no subprocess, network, node modules or writes in the vm). */
'use strict';
const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path'),crypto=require('node:crypto');
const input=path.join(__dirname,'..','design','garden-guard','M3A-随机道路生成室.html');
const html=fs.readFileSync(input,'utf8'),a=html.indexOf("const V='A4.1',bank="),b=html.indexOf('function sample(seed,filter)',a);
if(a<0||b<a||process.argv.length!==3||!/^[0-9]+$/.test(process.argv[2]))throw Error('expected the reviewed M3-A A4.1 generator and integer seed');
const pure=html.slice(a,b);
const pack=vm.runInNewContext(pure+`
if(bank.length!==27 || V!=='A4.1')throw Error('bank changed; review before accepting');
bank.map((b)=>{const z=batch(b,SEED);return {family:b.id,name:b.name,base:b.P,fail:z.fail,
 rows:z.good.map(g=>({j:g.j,p:g.P}))}})`,{SEED:Number(process.argv[2])>>>0},{timeout:12000,contextCodeGeneration:{strings:false,wasm:false}});
console.log(JSON.stringify({version:'A4.1',source_sha256:crypto.createHash('sha256').update(pure).digest('hex'),bank:pack}));
