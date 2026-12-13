// Offline study. Run from the project root with @napi-rs/canvas on NODE_PATH.
const {createCanvas,loadImage,Path2D}=require('@napi-rs/canvas')
const fs=require('fs'), dir=__dirname+'/'
const {sin,cos,PI,min,max}=Math
const clamp=t=>min(1,max(0,t))
const smooth=t=>clamp(t)**2*(3-2*clamp(t))
const cycle=36, stride=56
// Frame, chest height, pitch, fore toe x/clearance, hind toe x/clearance,
// heel x/clearance, ear lag. Coordinates relative to the moving root.
const keys=[
 [0,22,  0, 31,0,   1,0, -30,3,  4],
 [2,24, -4, 28,0,  -2,0, -32,4,  5],
 [4,31,-11, 29,12, -5,0, -33,9,  2],
 [6,39,-13, 34,25, -9,0, -34,17,-4],
 [9,48,-10, 40,32,-32,6, -43,24,-8],
 [12,54,-5, 45,34,-56,16,-47,30,-6],
 [16,56, 0, 48,31,-61,24,-46,31,-2],
 [20,53, 5, 51,23,-52,23,-45,30, 2],
 [24,45, 9, 49,11,-29,18,-38,27, 5],
 [27,37,11, 45,0, -10,11,-31,18, 7],
 [30,27, 8, 40.333,0, 2,4,-26,8, 8],
 [32,23, 4, 37.222,0, 7.222,0,-24,4, 6],
 [34,21, 1, 34.111,0, 4.111,0,-27,3, 3]
]
function pose(t){
 const n=keys.length
 let i=keys.findLastIndex(k=>k[0]<=t)
 function key(j){let a=keys[(j+n)%n].slice();a[0]+=cycle*Math.floor(j/n);return a}
 const a=key(i-1),b=key(i),c=key(i+1),d=key(i+2),h=c[0]-b[0],u=(t-b[0])/h
 let p=b.map((v,j)=>v+(c[j]-v)*smooth(u)+h*u*(1-u)*((1-u)*(c[j]-a[j])/(c[0]-a[0])-u*(d[j]-v)/(d[0]-b[0])))
 if(t>=27||t<=2){p[3]=45-(t>=27?t-27:t+9)*stride/cycle;p[4]=0}
 if(t>=32||t<=6){p[5]=1-(t>=32?t-36:t)*stride/cycle;p[6]=0}
 return p
}
let dusk=false
let brown='#873d1a'
let raw,upper
function prepare(sheet,twilight=false){
 dusk=twilight; brown=dusk?'#653e3a':'#873d1a'
 raw=createCanvas(192,192)
 let c=raw.getContext('2d')
 c.translate(192,0);c.scale(-1,1);c.drawImage(sheet,0,0,192,192,0,0,192,192)
 upper=createCanvas(192,192);c=upper.getContext('2d')
 c.clip(new Path2D('M40 30H160V119L143 123 Q142 135 132 137 L112 133 Q105 141 90 142 L92 135 Q77 147 64 136 L62 127 L43 128Z'))
 c.drawImage(raw,0,0)
}
// Piecewise bilinear displacement grid. Anchors keep the face and brass key rigid.
function deform(ear,load){
 const a=upper.getContext('2d').getImageData(0,0,192,192).data
 const out=createCanvas(192,192),ctx=out.getContext('2d'),buf=ctx.createImageData(192,192)
 const xs=[0,45,65,84,99,119,160],ys=[0,50,71,79,103,119,144]
 const grid=ys.map(y=>xs.map(x=>{
   const w=smooth((119-x)/74)*smooth((79-y)/9)
   const q=smooth((y-103)/32)*smooth((119-x)/35)
   return [w*ear*.24+q*load*2,w*ear+q*load*2.4]
 }))
 for(let y=20;y<144;y++)for(let x=35;x<160;x++){
   const i=xs.findLastIndex(v=>v<=x),j=ys.findLastIndex(v=>v<=y)
   const u=(x-xs[i])/(xs[i+1]-xs[i]),v=(y-ys[j])/(ys[j+1]-ys[j])
   function sample(k){
    const row=r=>grid[r][i][k]*(1-u)+grid[r][i+1][k]*u
    return row(j)*(1-v)+row(j+1)*v
   }
   const X=x+sample(0),Y=y+sample(1),dx=X%1,dy=Y%1
   const p=4*(Math.floor(Y)*192+Math.floor(X))
   for(let k=0;k<4;k++)buf.data[4*(192*y+x)+k]=
     ((1-dx)*a[p+k]+dx*a[p+k+4])*(1-dy)+dy*((1-dx)*a[p+k+768]+dx*a[p+k+772])
 }
 ctx.putImageData(buf,0,0);return out
}
function limb(c,points,widths,far=false){
 // Continuous tapered fur contour along a bent centre line.
 const sides=[[],[]]
 points.forEach(([x,y],i)=>{
   const [x0,y0]=points[max(0,i-1)],[x1,y1]=points[min(i+1,points.length-1)]
   const k=widths[i]/Math.hypot(x1-x0,y1-y0)
   for(let s=0;s<2;s++)sides[s].push([x+(1-2*s)*(y1-y0)*k,y-(1-2*s)*(x1-x0)*k])
 })
 const [tx,ty]=points.at(-1),[px,py]=points.at(-2)
 const angle=Math.atan2(ty-py,tx-px)
 const path=sides[0].concat([[tx+4*cos(angle),ty+4*sin(angle)]],sides[1].reverse())
 c.beginPath()
 for(let i=0;i<=path.length;i++){
   const [x,y]=path[i%path.length],[X,Y]=path[(i+1)%path.length]
   if(!i)c.moveTo((x+X)/2,(y+Y)/2)
   else c.quadraticCurveTo(x,y,(x+X)/2,(y+Y)/2)
 }
 c.closePath()
 const [x,y]=points.at(-1),g=c.createRadialGradient(x,y-3,1,x,y-3,26)
 const colors=dusk?(far?['#fbe1bf','#bdaba5','#6b7290','#47465e']:['#fff8e7','#fbe3c8','#9aabc6','#606788']):far?['#ffda9b','#dd8b48','#aa5222','#8a3519']:['#fff3d3','#ffdfa4','#f4a253','#c66729']
 colors.forEach((color,i)=>g.addColorStop([0,.34,.72,1][i],color))
 c.fillStyle=g;c.fill();c.lineWidth=1.65;c.strokeStyle=brown;c.stroke()
  c.save();c.clip();c.translate(tx,ty);c.rotate(angle)
 // Short strokes in paw-local coordinates, stable through the entire leap.
 for(let i=0;i<32;i++){
   const u=-2-(i*7.35)%22,v=6*sin(i*7.1)
   c.beginPath();c.moveTo(u,v);c.lineTo(u+2.1+sin(i),v*.86)
   c.strokeStyle=i%3?'#fff0ca45':'#6e301333';c.lineWidth=.8;c.stroke()
 }
 c.beginPath();c.moveTo(-9,-4);c.lineTo(-12,-2);c.lineTo(-8,-2)
 c.lineTo(-11,1);c.lineTo(-8,.4);c.lineTo(-10,3);c.lineTo(-5,4)
 c.lineTo(2,3);c.lineTo(3,-3);c.closePath()
 c.fillStyle='#fff3d649';c.fill()
 c.beginPath();c.moveTo(-1,1.4);c.quadraticCurveTo(1,1,3,2)
 c.strokeStyle='#a4532588';c.lineWidth=.95;c.stroke()
 c.beginPath();c.ellipse(-3,-2,3,1.3,0,0,2*PI);c.fillStyle='#fff6d455';c.fill()
 c.restore()
}
function draw(c,t,old=false,shadow=true){
 const [,h,deg,fx,fy,bx,by,hx,hy,ear]=pose(t)
 const phase=t/cycle,flight=clamp((phase-.16)/.60)
 const air=old?sin(PI*flight)**1.23:clamp((h-26)/30)
 c.save()
 if(old)c.translate((smooth(flight)-phase)*stride,0)
 c.fillStyle='rgba(83,55,29,'+(.23-.13*air)+')'
 if(shadow){c.beginPath();c.ellipse(0,1,44-9*air,9-3*air,0,0,2*PI);c.fill()}
 if(old){
   const squash=.115*sin(PI*clamp(phase/.16))**2+.068*sin(PI*clamp((phase-.76)/.19))**2
   c.translate(0,-19*air);c.scale(1+.30*squash,1-squash);c.drawImage(raw,-100,-156);c.restore();return
 }
 const r=deg*PI/180
 const at=(x,y)=>[x*cos(r)-y*sin(r),-h+y*cos(r)+x*sin(r)]
 for(const far of [true,false]){
   const d=far?8:0,reach=clamp((-bx-26)/28)
   const [sx,sy]=at(-22+d,2)
   const x=hx+d-2*reach,y=-hy-4-4*reach-(far?3:0),tx=bx+d+reach*(far?13:5),ty=-by-3.2-(far?3+reach*3:0)
   limb(c,[[sx,sy],[(sx+x)/2,(sy+y)/2-2-3*reach],[x,y],[(x+tx)/2,(y+ty)/2+2.6*reach],[tx,ty]],[11,9,6.5,5.2,4.1],far)
   if(far){
     c.save();c.translate(0,-h);c.rotate(r)
     c.fillStyle=dusk?'#807895':'#d67a32';c.strokeStyle=brown;c.lineWidth=1.6;c.beginPath();c.ellipse(0,1,30,14,0,0,2*PI);c.fill();c.stroke();c.restore()
   }
   const [ax,ay]=at(20+d,-2),px=fx+d,py=-fy-3.5-(far?4:0)
   limb(c,[[ax,ay],[ax-4+(px-ax)*.25,ay+(py-ay)*.47],[px-6,py-3],[px+2,py]],[12,10,6.8,4.9],far)
 }
 c.translate(0,-h);c.rotate(r)
 c.drawImage(deform(ear,clamp((34-h)/13)),-100,-124);c.restore()
}

async function main(){
 prepare(await loadImage('design/garden-guard/hare-study/wind_hare.png'))
 const sheet=createCanvas(1000,720),c=sheet.getContext('2d')
 c.fillStyle='#e5dbba';c.fillRect(0,0,1000,720)
 for(let i=0;i<16;i++){
   c.save();c.translate(125+250*(i%4),155+180*Math.floor(i/4));c.scale(1.12,1.12)
   draw(c,[0,3,6,8,10,12,16,20,23,25,27,29,30,32,34,35][i]);c.restore()
 }
 fs.writeFileSync(dir+'poses.png',sheet.toBuffer('image/png'))
}
function render(){
 const {GlobalFonts}=require('@napi-rs/canvas')
 GlobalFonts.registerFromPath('C:/Windows/Fonts/msyhbd.ttc','Study')
 for (let t=0;t<cycle;t+=.125){
   const p=pose(t),world=t*stride/cycle
   if(t>=27||t<=2)require('assert')(Math.abs(world+p[3]-(t>=27?87:31))<1e-6 && p[4]===0)
   if(t>=32||t<=6)require('assert')(Math.abs(world+p[5]-(t>=32?57:1))<1e-6 && p[6]===0)
 }
 const frame=createCanvas(800,486),c=frame.getContext('2d')
 function label(str,x,y,size,color){
   c.fillStyle=color;c.font=size+'px Study';c.textAlign='center';c.fillText(str,x,y)
 }
 for(let t=0;t<cycle;t++){
   c.fillStyle='#faf4e5';c.fillRect(0,0,800,486)
   for(let i=0;i<2;i++){
     const x=204+392*i
     c.fillStyle=i?'#e1ebd4':'#ede5cf'
     c.beginPath();c.roundRect(x-188,14,376,316,22);c.fill()
     label(i?'新样机  ·  后腿蹬伸':'原动作  ·  整体弹跳',x,52,20,i?'#365841':'#795338')
     for(let j=0;j<2;j++){
       const s=j?.53:1.42,y=j?446:289
       c.save();c.translate(x,y);c.scale(s,s)
       c.fillStyle='#78563130';c.fillRect(-110,1,220,1/s)
       for(let n=-4;n<=5;n++){
         const q=28*n-stride*t/cycle
         if(Math.abs(q)<106)c.fillRect(q,1,1.4/s,4/s)
       }
       draw(c,t,!i);c.restore()
     }
   }
   label('接近录像尺寸',400,366,16,'#84684b')
   c.fillStyle='#b394683d';c.fillRect(392,390,1,67)
   fs.writeFileSync(process.env.TEMP+'/hop'+t+'.png',frame.toBuffer('image/png'))
 }
}
if(require.main===module)main().then(render)
module.exports={prepare,draw}

