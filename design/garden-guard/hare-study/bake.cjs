/* From project root, node design/garden-guard/hare-study/bake.cjs.
 * Sources are the original move cell zero, native orientation, before rebaking.
 * Run after prepare_s5_battle_support if regenerating all the support actors. */
const {createCanvas,loadImage}=require('@napi-rs/canvas')
const {prepare,draw}=require('./study.cjs')
const fs=require('fs'),crypto=require('crypto')
const policy='tools/policy_garden_guard_s5_battle_support.json'
async function bake(){
 let manifest=fs.readFileSync(policy,'utf8')
 const sample=createCanvas(960,360),show=sample.getContext('2d')
 show.fillStyle='#eee4cd';show.fillRect(0,0,960,360)
 for(const [row,id] of ['wind_hare','wind_hare_twilight'].entries()){
   prepare(await loadImage(__dirname+'/'+id+'.png'),row===1)
   const sheet=createCanvas(1536,1152),c=sheet.getContext('2d')
   const entry=JSON.parse(manifest).images.find(item=>item.id===id+'_move')
   for(let i=0;i<42;i++){
     const x=i%8*192,y=Math.floor(i/8)*192
     c.save();c.translate(x+96,y+156);c.scale(-1,1);draw(c,i*36/42,false,false);c.restore()
     const pixels=c.getImageData(x,y,192,192).data
     for(let k=0;k<192;k++)for(const p of [k,191*192+k,k*192,k*192+191]){
       if(pixels[p*4+3])throw Error('atlas edge '+id+' '+i)
     }
     const col=[0,7,13,19,26,32].indexOf(i)
     if(col>=0){
       show.save();show.translate(80+160*col,163+180*row);show.scale(-1,1)
       show.drawImage(sheet,x,y,192,192,-96,-156,192,192);show.restore()
     }
   }
   const png=sheet.toBuffer('image/png')
   fs.writeFileSync(entry.target.replace('res://','game/'),png)
   manifest=manifest.replace(entry.sha256,crypto.createHash('sha256').update(png).digest('hex'))
 }
 fs.writeFileSync(policy,manifest)
 fs.writeFileSync(__dirname+'/in-game-poses.png',sample.toBuffer('image/png'))
}
bake()
