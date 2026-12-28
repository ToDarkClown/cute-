'use strict';
const $ = s => document.querySelector(s);
const names = ['守卫','怪物','首领','机制'];
const poses = {idle:'待机',move:'移动',attack:'出手',heal:'治疗',aura:'光环',support_cast:'施法',cast:'施法姿态'};
const selected = [0,0,0,0];
const cache = new Map();
let tab=0, route=0, tier=0;
const btn = (label, active, action) => '<button aria-pressed="'+active+'" class="'+(active?'on':'')+'" onclick="'+action+'">'+label+'</button>';
const note = (title,text) => '<div class="note"><h3>'+title+'</h3>'+text+'</div>';
const levels = (text,ids) => '<h3 style="margin-top:18px">'+text+' · '+ids.length+' 关</h3><div class="levels">'+ids.join(' ')+'</div>';
function draw(canvas,clip,play=false){
  const [path,w,h,cells,fps]=clip;
  let img=cache.get(path);
  if(!img){
    img=new Image();
    img.src=encodeURI('../../../game/'+path);
    cache.set(path,img);
  }
  const token={};
  canvas.token=token;
  canvas.width=w;
  canvas.height=h;
  const ctx=canvas.getContext('2d');
  let i=0;
  function tick(){
    if(canvas.token!==token || !canvas.isConnected)return;
    const [x,y]=cells[i];
    ctx.clearRect(0,0,w,h);
    ctx.drawImage(img,x,y,w,h,0,0,w,h);
    if(play && cells.length>1){
      i=(i+1)%cells.length;
      setTimeout(tick,1000/fps);
    }
  }
  if(img.complete && img.naturalWidth)tick();
  else img.addEventListener('load',tick,{once:true});
}
function openTab(i){
  tab=i;
  route=tier=0;
  $('input').value='';
  $('nav').innerHTML=names.map((n,j)=>btn(n+' '+pages[j].length,j===i,'openTab('+j+')')).join('');
  list();
  render();
}
function choose(i){
  selected[tab]=i;
  route=tier=0;
  list();
  render();
}
function list(){
  const term=$('input').value.trim().toLowerCase();
  const parent=$('#list');
  const top=parent.scrollTop, left=parent.scrollLeft;
  parent.replaceChildren();
  pages[tab].forEach((e,i)=>{
    const routes=Object.values(e.paths||{});
    if(![e.name,e.id,e.warn,...routes.map(p=>p[0][0]),...(e.levels||[])].join(' ').toLowerCase().includes(term))return;
    const b=document.createElement('button');
    b.onclick=()=>choose(i);
    b.className=i===selected[tab]?'on':'';
    b.innerHTML='<small>'+(tab===2?e.id:String(i+1).padStart(2,'0'))+'</small>'+e.name;
    parent.append(b);
    const clip=routes.length?routes[0][1][0][0][e.id==='claude'?'move':'idle']:e.poses?.idle;
    if(clip || tab===2){
      const c=document.createElement('canvas');
      b.prepend(c);
      if(clip)draw(c,clip);else frost(c);
    }
  });
  if(!parent.childElementCount)parent.textContent='本册没有匹配条目';
  parent.scrollTop=top;
  parent.scrollLeft=left;
}
function render(){
  const i=selected[tab], e=pages[tab][i];
  let html='<div class="line"><h2>'+e.name+'</h2><small>'+names[tab]+'篇　/　'+(i+1)+' · '+pages[tab].length+'</small></div>';
  let clips=e.poses;
  const hero=text=>'<div class="hero"><div><div class="scene">'+'<canvas></canvas>'+'</div><div class="tools"></div></div><div>'+text+'</div></div>';
  if(tab===0){
    const paths=Object.values(e.paths);
    const [path,stages,pair]=paths[route];
    const [art,reach,value,seconds]=stages[tier];
    clips=art;
    const labels=['原形 E0','一进','超级进化'];
    html+='<div class="flex">'+paths.map((p,j)=>btn(p[0][0],route===j,'route='+j+';render()')).join('')+'</div>';
    html+=hero('<h3>'+e.role+' · 招募 '+e.cost+' 粮　·　生命 '+e.hp+'</h3><div class="stats">'+e.output+' '+value+'　范围 '+reach+'　间隔 '+seconds+' 秒</div>'+(e.id==='bell' || e.id==='deepseek'?path[2]:e.base)+(e.id==='claude'?' 火伤预算包含直击与两跳地火。':'')+'<p class="caption">普通地 · 无加成　/　每阶另付 '+e.price+' 粮</p><div class="flex">'+labels.map((v,j)=>btn(v,j===tier,'tier='+j+';render()')).join('')+'</div>');
    html+='<div class="caption">'+e.output+'　'+stages.map(s=>s[2]).join(' → ')+'　　 范围　'+stages.map(s=>s[1]).join(' → ')+'</div>';
    html+=['选定方向','一进','超级进化'].map((v,j)=>'<div class="entry '+(j===tier?'current':'')+'"><strong>'+v+'</strong>'+path[j+2]+'</div>').join('')+note('搭档与站位',pair);
  }else if(tab===1){
    html+=hero('<h3>基础生命 '+e.hp+'　·　移速 '+e.speed+'　·　漏防 '+e.leak+'</h3><div class="stats">物抗 '+e.physical_resist_pct+'%　术抗 '+e.arcane_resist_pct+'%</div>'+(e.damage?'接敌 '+e.damage+' 伤害 / '+e.seconds+' 秒':'远程投掷 · 伤害依关卡与攻击机制结算'));
    html+='<h3>沿路行进 · 危险动作</h3>'+e.skill+note('应对',e.tip)+(e.levels.length?levels('波表直接出场',e.levels):'<p class="caption">'+(e.id==='slimelet'?'花苞史莱姆分裂产生':'当前波表无直接出场记录')+'</p>');
  }else if(tab===2){
    html+=hero('<h3>'+e.id+'　·　配置生命 '+e.hp+'</h3><div class="stats">第 '+e.wave+' 波　/　'+e.lane+' 号口　·　第 '+e.end+' 波清尾</div>'+e.base);
    html+='<h3>'+e.warn+'</h3>'+e.effect+note('预警出现时','优先集火首领，预警期间让它损失足够生命可以打断本关专招。留意其他入口。');
  }else{
    html+='<h3>田间规则</h3>'+e.detail+note('布阵笔记',e.tip)+levels('适用关卡',e.levels);
  }
  $('article').innerHTML=html;
  if(!$('.scene canvas'))return;
  if(!Object.keys(clips).length){frost($('.scene canvas'));return;}
  function play(pose){
    for(const b of document.querySelectorAll('.tools button'))b.className=b.dataset.pose===pose?'on':'';
    draw($('.scene canvas'),clips[pose],true);
  }
  for(const k of Object.keys(clips)){
    const b=document.createElement('button');
    b.textContent=poses[k];
    b.dataset.pose=k;
    b.onclick=()=>play(k);
    $('.tools').append(b);
  }
  const quiet=matchMedia('(prefers-reduced-motion: reduce)').matches;
  if(quiet)draw($('.scene canvas'),clips.idle);
  else play(tier?'attack':e.id==='claude'?'move':'idle');
}
$('input').oninput=list;
openTab(0);

