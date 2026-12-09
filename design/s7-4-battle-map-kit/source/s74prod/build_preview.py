from pathlib import Path
import json,html,base64
D=Path(__file__).resolve().parent
P=D/'pack'
a=json.loads((P/'data/layouts.json').read_text())
b=json.loads((P/'data/placements.json').read_text())
source=r'''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><title>S7-4 六区分层素材自检</title>
<style>:root{color-scheme:dark}body{margin:26px auto;width:min(1020px,94vw);background:#1e2b29;color:#eae6d7;font:16px system-ui,sans-serif}h1{font-size:26px}p{line-height:1.5;color:#d0d7c5}section{margin:12px 0;display:flex;flex-wrap:wrap;gap:14px}label{white-space:nowrap}button,select{padding:8px 12px;border:1px solid #6d816f;background:#334740;color:#f2ead2;border-radius:7px}svg{display:block;width:100%;height:auto;background:#46514b;border-radius:8px}small{color:#bdcab7}</style>
<h1>S7-4 六区分层素材自检</h1>
<p>这是素材合成预览，不是 Godot 实机。可关闭单层检查：关掉道路和守位后，地表、地形图中不会留下战斗图案。</p>
<section><select id="pick"></select><button id="mode">看已确认设计</button></section>
<section id="toggles"><label><input id="ground" type="checkbox" checked>地表</label><label><input id="terrain" type="checkbox" checked>地形</label><label><input id="route" type="checkbox" checked>路线 / 桥</label><label><input id="scenery" type="checkbox" checked>场景摆放</label><label><input id="combat" type="checkbox" checked>守位 / 设施</label></section>
<main id="samples"></main><p><small>动态路线按本包正式关坐标示意，实际材质、分层、点位、预警与遮挡仍由游戏检查。此页离线读取包内 PNG，请解压后打开。</small></p>
<script>const layouts=@@LAYOUTS@@, layers=@@PLACEMENTS@@, names=layouts.samples;
const pick=document.getElementById('pick'), area=document.getElementById('samples'), mode=document.getElementById('mode');
let ref=false;function checked(k){return document.getElementById(k).checked}
const pix=(a)=>[60+56*a[0],88+56*a[1]],hyp=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1]);
function centerline(a){let q=a.map(pix);q[0][0]=-30;q[q.length-1][0]=901;let d='M'+q[0].join(' ');for(let j=1;j<q.length-1;j++){let A=q[j-1],B=q[j],C=q[j+1],u=hyp(A,B),v=hyp(B,C),k=Math.min(27,.45*u,.45*v);d+=' L'+[B[0]+(A[0]-B[0])*k/u,B[1]+(A[1]-B[1])*k/u].join(' ')+' Q'+B.join(' ')+' '+[B[0]+(C[0]-B[0])*k/v,B[1]+(C[1]-B[1])*k/v].join(' ')}return d+' L'+q.at(-1).join(' ')}
function pattern(id,href,size){return `<pattern id="${id}" patternUnits="userSpaceOnUse" width="${size}" height="${size}"><image href="${href}" width="${size}" height="${size}"/></pattern>`}
function render(){const l=names[+pick.value],m=layers.regions[l.theme], root='../assets/'+l.theme+'/';
if(ref){area.innerHTML=`<img style="display:block;width:100%;border-radius:8px" src="${l.id}_${l.theme}_approved.png" alt="已确认设计图">`;return}
const defs=pattern('road',root+'road_tile.png',232)+pattern('edge',root+'road_shoulder_tile.png',232)+
 (l.bridge_spans_visual_only.length?pattern('bridge',root+'bridge_tile.png',118):'');
let body='';
if(checked('ground'))body+=`<image href="${root}ground.png" width="960" height="540" preserveAspectRatio="none"/>`;
if(checked('terrain'))body+=`<image href="${root}terrain.png" width="960" height="540"/>`;
if(checked('route')){
const paths=l.paths.map(centerline);for(const edge of [true,false])for(const a of paths)body+=`<path d="${a}" stroke="url(#${edge?'edge':'road'})" stroke-width="${edge?57:52}" stroke-linecap="round" fill="none"/>`;
for(const v of l.bridge_spans_visual_only)body+=`<path d="M${v.from_board_px.join(' ')} L${v.to_board_px.join(' ')}" stroke="url(#bridge)" stroke-width="50" fill="none"/>`}
if(checked('scenery'))for(const a of m.sprites){const [x,y]=a.top_left_board_px,[w,h]=a.draw_size_board_px;body+=`<image href="../${a.path}" x="${x}" y="${y}" width="${w}" height="${h}"/>`}
if(checked('combat')){
for(const a of l.pads){const [x,y]=pix(a);body+=`<ellipse cx="${x}" cy="${y}" rx="18" ry="12" fill="#6b7c69" fill-opacity=".64" stroke="#e0deaa" stroke-width="1.5"/>`}
for(const a of l.facilities){const [x,y]=pix(a);body+=`<rect x="${x-10}" y="${y-9}" width="20" height="17" rx="3" fill="#877a55" stroke="#ead4a6" /><path d="M${x-4} ${y}h8 M${x} ${y-4}v8" stroke="#f8efbc" stroke-width="1.5"/>`}}
area.innerHTML=`<svg viewBox="0 0 960 540" aria-label="${l.region_name} ${l.id}"><defs>${defs}</defs>${body}</svg>`}
names.forEach((q,i)=>pick.add(new Option(q.id+' · '+q.region_name,String(i))));pick.value='3';pick.onchange=render;
for(const a of document.querySelectorAll('input'))a.onchange=()=>{ref=false;mode.innerText='看已确认设计';render()};
mode.onclick=()=>{ref=!ref;mode.innerText=ref?'返回分层合成':'看已确认设计';render()};render();
</script></html>'''
(P/'reference/分层预览.html').write_text(source.replace('@@LAYOUTS@@',json.dumps(a,ensure_ascii=False)).replace('@@PLACEMENTS@@',json.dumps(b,ensure_ascii=False)))
