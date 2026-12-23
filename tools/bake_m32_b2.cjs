/* Read-only extraction of the project's reviewed M3B2 HTML composition code.
   Node receives only Annex rows on stdin; the isolated VM has no browser, require or filesystem. */
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const crypto=require("node:crypto"),dir=path.join(__dirname,"../design/garden-guard");
const bytes=fs.readFileSync(path.join(dir,fs.readdirSync(dir).find(n=>/^M3B2-.+\.html$/.test(n))));
const h=bytes.toString("utf8").replace(/\r\n/g,"\n");
const cut=(a,b)=>{const i=h.indexOf(a),j=h.indexOf(b,i+1); if(i<0||j<0) throw Error("B2 source missing "+a);return h.slice(i,j)};
const regions=h.split("\n").find(l=>l.startsWith("const regions="));
const src=[cut("const key=","const fingerprint="),cut("function tracks(","function facts("),regions,cut("const step=56","function fill("),cut("const root74=","let version=2"),cut("function forestFrame(","function poolShadow("),cut("function bunch(","function liveLayer(")].join("\n");
const digest=crypto.createHash("sha256").update(src).digest("hex");
const ctx=vm.createContext({input:JSON.parse(fs.readFileSync(0,"utf8"))},{codeGeneration:{strings:false,wasm:false}});
const run=`
const out=[];
for(const row of input){
 const zone=row.z-1,region=regions[zone],art=palette(region),lanes=row.P.map(expand),s=new Set(lanes.flatMap(l=>l.map(key)));
 const reserves=row.rs.map(key),abstractSpace=Array.from({length:120},(_,i)=>i).filter(k=>!s.has(k)&&!reserves.includes(k));
 const d={free:abstractSpace.map(point),b:{id:row.id},lanes};
 const a=study(d);if(JSON.stringify(a.top)!==JSON.stringify(row.top))throw Error(row.sample+" strongest mismatch");
 const oldFree=abstractSpace.filter(k=>![...row.boxes,...row.seals,...row.solid].includes(k));
 const keep=[...new Set([...a.keep,row.high])];
 const fixedObjectives={P10:[57,33,56,62]}; // two witnessed free defense arcs in independent-basket scenario
 const stopIndices=row.sample==='P11'?[3,7,11,16,20,23,26]:row.sample==='P03'?[5]:[];
 for (const idx of stopIndices){const stop=lanes[0][idx],near=around(stop).map(key).filter(k=>oldFree.includes(k));const best=a.score.find(([k])=>near.includes(k));if(best)keep.push(best[0]);}
 for (const k of fixedObjectives[row.sample]||[])if(oldFree.includes(k))keep.push(k);
 if(row.sample==='P09'){ // Original 24-player pressure drill still needs one spare tile.
 const available=oldFree.filter(k=>!keep.includes(k)&&!row.top.includes(k));
 // Protect the canonical 25 legal deployment cells; B2 may still regroup the old blockers.
 keep.push(...available);}
 for(const box of row.boxes){const choices=around(point(box)).map(key).filter(k=>oldFree.includes(k));if(!choices.length)throw Error("annex blocked box");keep.push(choices[0]);}
 const parts=row.props.filter(p=>row.hard.includes(p[1])).map(([id,k,x,y])=>({id,x,y,cells:[k],why:'强位实体',group:0}));
 const old={zone,seed:row.seed,level:row.l,keep,top:row.top,hard:row.hard,boxes:row.boxes,seals:row.seals,parts,free:oldFree};
 const shaped=compose(d,old);
 if(!shaped.safe)throw Error("no melee "+row.sample);
 const rectInfo=(file,x,y,w,h)=>[file,+x.toFixed(2),+y.toFixed(2),+w.toFixed(2),+h.toFixed(2)];
 const accents=[],edges=[];
 const toRow=(p)=>[p.id,p.cells[0],+p.x.toFixed(2),+p.y.toFixed(2),p.group||0,p.why];
 for(let p of shaped.parts)bunch({},(...args)=>{accents.push([p.cells[0],...rectInfo(...args)])},region,shaped,p);
 forestFrame({},(...args)=>{edges.push(rectInfo(...args))},region,shaped,d);
 out.push({sample:row.sample,props:shaped.parts.map(toRow),low:shaped.ground.map(toRow),solid:shaped.solid,free:shaped.free.length,groups:shaped.groups,accents,edges,keep,sz:Object.fromEntries(Object.entries(art).map(([k,v])=>[k,v.slice(0,3)]))});
}
JSON.stringify(out)`;
const json=new vm.Script(src+"\n"+run,{filename:"m32-local-B2-recipe"}).runInContext(ctx,{timeout:15000});
process.stdout.write(JSON.stringify({recipe_sha256:digest,rows:JSON.parse(json)}));
