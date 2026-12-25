/* Offline JSONL worker. The read-only source recipe is approved by the frozen M32 B2 checker.
 * No filesystem access inside the recipe VM. Never consume formal game PRNG or edit the HTML. */
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm"), crypto=require("node:crypto"), readline=require("node:readline");
const dir=path.resolve(__dirname,"../design/garden-guard");
const html=fs.readFileSync(path.join(dir,fs.readdirSync(dir).find(n=>/^M3B2-.+\.html$/.test(n))),"utf8").replace(/\r\n/g,"\n");
const cut=(a,b)=>{let i=html.indexOf(a),j=html.indexOf(b,i+1);if(i<0||j<0)throw Error("B2 recipe not found "+a);return html.slice(i,j)};
const src=[cut("const key=","const fingerprint="),cut("function tracks(","function facts("),html.split("\n").find(l=>l.startsWith("const regions=")),cut("const step=56","function fill("),cut("const root74=","let version=2"),cut("function forestFrame(","function poolShadow("),cut("function bunch(","function liveLayer(")].join("\n");
const digest=crypto.createHash("sha256").update(src).digest("hex");
if(digest!=="a0d59df91b2913d78d6c1c62e4cc2910311824eff0279e2bfedb51fdd23e0744")throw Error("B2 recipe changed: review required");
const ctx=vm.createContext({},{codeGeneration:{strings:false,wasm:false}});
const body=`
function dispatch(row){
 if(row.op==="catalog") return regions.map(z=>({name:z.name,bg:z.bg,road:z.road,edge:z.edge,art:palette(z)}));
 if(row.op==='edges'){const result=[];forestFrame({},(f,x,y,w,h)=>result.push([f,...[x,y,w,h].map(x=>+x.toFixed(3)),-1]),regions[row.zone],{seed:row.env,zone:row.zone},{lanes:row.lanes});return result}
 const z=regions[row.zone];const d={b:{id:'M45'},lanes:row.lanes,free:row.free.map(point)};
 const measured=study(d),keep=Array.from(new Set([...measured.keep,...(row.keep||[])])).filter(k=>Number.isInteger(k));
 const old={zone:row.zone,seed:row.seed,level:row.level,keep,top:measured.top,hard:[],boxes:[],seals:[],parts:[],free:row.free};
 const shaped=compose(d,old);if(!shaped.safe)throw Error("no legal melee coverage in one or more lanes");
 const ac=[],ed=[],round=x=>+x.toFixed(3),rec=(f,x,y,w,h)=>[f,round(x),round(y),round(w),round(h)];
 for(const p of shaped.parts)bunch({},(...a)=>ac.push([...rec(...a),p.cells[0]]),z,shaped,p);
 forestFrame({},(...a)=>ed.push([...rec(...a),-1]),z,{...shaped,seed:row.env},d);
 const record=p=>[p.id,p.cells[0],round(p.x),round(p.y),p.group,p.why];
 return {props:shaped.parts.map(record),low:shaped.ground.map(record),accents:ac,edges:ed,keep,top:measured.top};
}
`;
new vm.Script(src+"\n"+body).runInContext(ctx,{timeout:5000});
const run=new vm.Script("dispatch(request)");
const rl=readline.createInterface({input:process.stdin,terminal:false});rl.on("line",line=>{try{ctx.request=JSON.parse(line);const result=run.runInContext(ctx,{timeout:6000});process.stdout.write(JSON.stringify({result})+"\n");}catch(e){process.stdout.write(JSON.stringify({error:String(e.message)})+"\n");}});
