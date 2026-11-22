"""Render the proposal as a self-contained local HTML review and React canvas.

This only writes design artifacts. No network, game imports, or player saves.
"""
from pathlib import Path
import argparse
import json

HERE = Path(__file__).resolve().parent


def bundle():
    read = lambda name: json.loads((HERE/name).read_text(encoding="utf-8"))
    spec, campaign, audit = read("balance_spec.json"), read("campaign_proposal.json"), read("current_audit.json")
    levels = []
    for level in campaign["levels"]:
        item = {k:level[k] for k in ["id","name","chapter","goal","lane_count","initial_food","team_cap","hp_multiplier"]}
        item["waves"] = [{k:w[k] for k in ["wave","profile","name","count","total_entities_upper_bound","resolved_threat","target_threat_budget","first_spawn_tick_by_lane","last_spawn_tick","spawns","groups"]} for w in level["waves"]]
        levels.append(item)
    return {"spec":spec,"levels":levels,"old":audit["guardians"],"chapters":audit["chapters"],"breakpoints":read("breakpoints.json"),"sources":read("sources.json")["sources"],"validation":read("design_validation.json")}


HTML = r'''<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>守住萝卜田 · 战斗重设计</title>
<style>
:root{color-scheme:light;--bg:#f7f6f1;--panel:#fffefa;--ink:#24352d;--muted:#667369;--line:#d8ddd4;--accent:#30634b;--soft:#e8eee7}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:15px/1.65 "Microsoft YaHei UI","Microsoft YaHei",system-ui,sans-serif}main{max-width:1200px;margin:auto;padding:40px 32px 64px}header{display:flex;justify-content:space-between;gap:24px;align-items:flex-start}h1{font-size:28px;line-height:1.4;margin:8px 0 12px}h2{font-size:21px;margin:0 0 14px}h3{font-size:17px;margin:8px 0}p{margin:8px 0 18px}.eyebrow{font-size:12px;letter-spacing:2px;color:var(--accent);font-weight:700}.muted,small{color:var(--muted)}.status{padding:8px 14px;background:var(--soft);font-size:13px;white-space:nowrap}.intro{max-width:780px}.summary{display:grid;grid-template-columns:repeat(4,1fr);gap:16px;margin:28px 0}.metric{padding:8px 0 8px 18px;border-left:2px solid var(--line)}.metric strong{display:block;font-size:25px;font-weight:600}.metric span{font-size:13px;color:var(--muted)}nav{display:flex;flex-wrap:wrap;gap:6px;margin:28px 0 32px;border-bottom:1px solid var(--line);padding-bottom:12px}button,select{font:inherit;border:1px solid var(--line);background:var(--panel);color:var(--ink);padding:7px 12px;border-radius:4px}button{cursor:pointer}nav button{border:0;background:none;padding:8px 16px}nav button[aria-selected=true]{background:var(--accent);color:white}button:hover{background:var(--soft)}nav button[aria-selected=true]:hover{background:var(--accent)}.split{display:grid;grid-template-columns:minmax(0,1.25fr) minmax(260px,.75fr);gap:32px}.rule{border-top:1px solid var(--line);padding:18px 0}.rule strong{display:block;margin-bottom:5px}.panel{background:var(--panel);border:1px solid var(--line);padding:22px}.chips{display:flex;gap:10px;flex-wrap:wrap}.chip{font-size:13px;background:var(--soft);padding:4px 9px}.toolbar{display:flex;align-items:center;flex-wrap:wrap;gap:12px;margin-bottom:20px}label{display:inline-flex;align-items:center;gap:8px;font-size:13px}.table-wrap{overflow:auto;border:1px solid var(--line);margin:14px 0 22px}table{border-collapse:collapse;width:100%;font-size:13px;text-align:left;background:var(--panel)}th{color:var(--muted);font-weight:500;background:var(--soft);white-space:nowrap}th,td{padding:11px 12px;border-bottom:1px solid var(--line);vertical-align:top}tr:last-child td{border-bottom:0}.unit-name{white-space:nowrap;font-weight:600}.num{font-variant-numeric:tabular-nums;white-space:nowrap}.detail{display:grid;grid-template-columns:1fr 1fr;gap:28px;margin:22px 0}.detail p{font-size:14px}.label{color:var(--muted);font-size:12px;display:block;margin:0 0 6px}.value{font-size:24px;font-weight:600}a{color:var(--accent);text-underline-offset:3px}.timeline{width:100%;min-width:600px;display:block}.timeline-wrap{overflow:auto;background:var(--panel);border:1px solid var(--line);padding:18px 12px;margin:20px 0}.timeline text{font-family:inherit;font-size:12px;fill:var(--muted)}.legend{display:flex;flex-wrap:wrap;gap:10px;font-size:12px;margin:12px 0}.legend span{padding-right:10px;border-right:1px solid var(--line)}.notice{padding:12px 16px;background:var(--soft);font-size:13px;margin:18px 0}.source{padding:16px 0;border-top:1px solid var(--line)}.source p{margin:6px 0;font-size:14px}.foot{border-top:1px solid var(--line);padding-top:18px;margin-top:36px;font-size:12px;color:var(--muted)}.bar{height:8px;background:var(--soft);margin:4px 0}.bar i{height:100%;display:block;background:var(--accent)}input[type=range]{accent-color:var(--accent);width:160px}code{font-size:12px;overflow-wrap:anywhere}details{margin:14px 0}summary{cursor:pointer;font-size:14px}button:focus-visible,select:focus-visible,input:focus-visible,a:focus-visible{outline:3px solid var(--accent);outline-offset:3px}
@media(max-width:800px){main{padding:24px 16px}.split,.detail{grid-template-columns:1fr;gap:16px}header{display:block}.status{display:inline-block;margin-top:8px}.summary{grid-template-columns:1fr 1fr}h1{font-size:24px}nav{gap:2px}nav button{padding:8px 10px}}
</style>
<main><header><div><div class="eyebrow">GARDEN GUARD / S5 / BALANCE 2.0</div><h1>怪物有任务，守卫有分工，波次有节奏。</h1><p class="intro muted">按GitHub源码与成熟塔防的一手资料重新设计。属性、技能、出生间隔与路线先后顺序可在这里逐项复核。</p></div><div class="status">原方案审阅 · 已实装 S5-2<br><small>方案：2026-11-19 · 实装：2026-11-21</small></div></header>
<div class="summary"><div class="metric"><strong>8 / 8</strong><span>守卫 / 怪物形态（含子体）</span></div><div class="metric"><strong>100 / 516</strong><span>关卡 / 完整编排波次</span></div><div class="metric"><strong>2–38只</strong><span>每波直接编队，不含分裂子体</span></div><div class="metric"><strong>20 Hz</strong><span>固定逻辑频率，时间以秒展示</span></div></div>
<nav id="tabs" aria-label="设计内容"></nav><section id="content"></section><div class="foot">来源：2026-11-19当前工作区与本轮设计数据。设计算术检查通过，不代表正式模型通关或人工体验验收。没有生成新发行版。完整规则见同目录JSON和《S5-怪物守卫与波次重设计》。</div></main>
<script>const DATA=__DATA__;
const $=s=>document.querySelector(s), gs=DATA.spec.guardians, es=DATA.spec.enemies, E=Object.fromEntries(es.map(e=>[e.id,e])), G=Object.fromEntries(gs.map(g=>[g.id,g]));
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const n=v=>Number(v).toFixed(2).replace(/\.?0+$/,'');const sec=t=>n(t/20);const type=t=>({physical:'物理',arcane:'术式',none:'无伤害'}[t]||t);
let tab='overview',levelId='G001',waveIndex=0,selectedGuard='bigmouth',selectedEnemy='shell_slime',hpFactor=1;
const table=(heads,rows)=>'<div class="table-wrap"><table><thead><tr>'+heads.map(x=>'<th>'+x+'</th>').join('')+'</tr></thead><tbody>'+rows.map(r=>'<tr>'+r.map(x=>'<td>'+x+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
const options=(items,current)=>items.map(([v,t])=>'<option value="'+esc(v)+'"'+(String(v)===String(current)?' selected':'')+'>'+esc(t)+'</option>').join('');
const metric=(v,t)=>'<div><span class="label">'+t+'</span><span class="value">'+v+'</span></div>';
function renderTabs(){ $('#tabs').innerHTML=[['overview','设计重点'],['guards','守卫属性'],['enemies','怪物属性'],['waves','100关出怪'],['lab','克制计算'],['sources','研究与验证']].map(([id,title])=>'<button data-tab="'+id+'" role="tab" aria-selected="'+(id===tab)+'">'+title+'</button>').join('');document.querySelectorAll('[data-tab]').forEach(b=>b.onclick=()=>{tab=b.dataset.tab;render()}); }
function overview(){return '<div class="split"><div><h2>先修正战斗关系</h2>'+[['真实拦截','大嘴挡住两名地上敌人，溢出者继续前进。前排生命、医师治疗和后排覆盖开始共同决定接战结果。'],['伤害分工可验证','重甲60%物抗、0术抗；药篓蜗牛25%术抗。长颈负责高效物理点杀，潮汐和结界提供术式火力。'],['路线依次施压','原审计的516波首怪全部同帧入场；新方案明确组内间隔、路线首发时差与分段总攻，已接入运行队列。'],['控制有上限','减速取最强值，普通上限50%、精英35%；推退有再推间隔，避免无限控制。']].map(([a,b])=>'<div class="rule"><strong>'+a+'</strong><span class="muted">'+b+'</span></div>').join('')+'</div><aside><div class="panel"><h3>第一关怎样开始</h3><p>4粮，两个大嘴；各守一路。</p><p>第1波：第1路0秒，第2路5秒。<br>第2波：4只，间隔3.2秒。<br>第3波：6只，间隔2.6秒。</p><small>只用现有角色与道路。怪物出场前，先让玩家读懂两条防线。</small></div><div class="notice">本页保留原方案数值与编排。正式Godot实现、天赋适配及自动回归证据见<a href="../S5-战斗重设计实装报告.md">S5战斗重设计实装报告</a>；未进行人工试玩。</div><h3>恢复波真的降压</h3><p class="muted">采用上一波已解析威胁×0.78，而不是继续增长的章节预算。击杀不产粮，保留种植与筹备经济。</p></aside></div>';}
function guards(){const g=G[selectedGuard],old=DATA.old.find(x=>x.id===g.id);return '<h2>守卫基础属性</h2><p class="muted">零天赋、零改良、默认形态、非高地；全部守卫部署后移速为0。伤害是单次原始命中值。</p>'+table(['守卫／定位','粮','HP','伤害／治疗','间隔（秒）','次／秒','范围（像素）','挡'],gs.map(g=>['<span class="unit-name">'+esc(g.name)+'</span><br><small>'+g.role+'</small>',g.cost,g.hp,g.heal?'治疗 '+g.heal:g.damage+' '+type(g.damage_type),sec(g.interval_ticks),n(20/g.interval_ticks),g.radius,g.block]))+'<div class="toolbar"><label>查看技能 <select id="guard">'+options(gs.map(g=>[g.id,g.name]),selectedGuard)+'</select></label></div><div class="detail"><div><span class="label">'+esc(g.role)+'</span><h3>'+esc(g.skill.name)+'</h3><p>'+esc(g.skill.trigger)+'</p><span class="chip">物抗 '+g.physical_resist_pct+'% / 术抗 '+g.arcane_resist_pct+'%</span></div><div><span class="label">使用时机</span><p>'+esc(g.strength)+'</p><span class="label">需要队友补足</span><p>'+esc(g.weakness)+'</p></div></div><div class="notice">当前源码有效基础值：'+esc(old.name)+'，'+old.hp+'HP，'+(old.heal?'治疗'+old.heal:old.damage+'伤害')+'／'+sec(old.interval_ticks)+'秒，范围'+old.radius+'。已计入S5反馈覆盖；不是直接抄原content.json。</div>';}
function enemies(){const e=E[selectedEnemy];return '<h2>怪物基础属性</h2><p class="muted">怪物普通攻击均为物理；漏怪扣血与对守卫攻击独立。关卡HP倍率另算，速度和攻击不随章节膨胀。</p>'+table(['怪物／职责','HP','移速（像素/秒）','攻击／间隔（秒）','物抗／术抗','漏怪','首次关卡'],es.map(e=>['<span class="unit-name">'+esc(e.name)+'</span><br><small>'+e.role+'</small>',e.hp,e.charge_speed?e.speed+' → '+e.charge_speed:e.burrow_speed?e.speed+' / 地下'+e.burrow_speed:e.speed,e.damage+' / '+sec(e.interval_ticks),e.physical_resist_pct+'% / '+e.arcane_resist_pct+'%',e.leak,e.spawn_only?'仅分裂':'G'+String(e.intro_level).padStart(3,'0')]))+'<div class="toolbar"><label>查看机制 <select id="enemy">'+options(es.map(e=>[e.id,e.name]),selectedEnemy)+'</select></label></div><div class="detail"><div><h3>'+esc(e.name)+' · '+e.role+'</h3><p>'+esc(e.skill)+'</p></div><div><span class="label">应对方式</span><p>'+esc(e.counter)+'</p><span class="label">基础威胁权重</span><p>'+e.threat+'（编排初始权重，未实战拟合）</p></div></div><div class="notice">精英：生命×1.6、伤害×1.2、速度不变、漏怪+1。每波最多1只，提前预告。分裂子体倍率仅计算一次。</div>';}
function timeline(level,w){const end=Math.max(15,Math.ceil(w.last_spawn_tick/100)*5+5),width=920,x=t=>90+(width-120)*(t/20/end),height=90+level.lane_count*64;let s='<svg class="timeline" viewBox="0 0 '+width+' '+height+'" aria-label="各路线出场时间线，横轴开波后秒数，纵轴路线">';for(let t=0;t<=end;t+=5){const px=x(t*20);s+='<line x1="'+px+'" x2="'+px+'" y1="24" y2="'+(height-45)+'" stroke="var(--line)"/><text x="'+px+'" y="'+(height-22)+'" text-anchor="middle">'+t+'s</text>'}for(let lane=0;lane<level.lane_count;lane++){let y=46+lane*64;s+='<text x="8" y="'+(y+4)+'">第'+(lane+1)+'路</text><line x1="90" x2="'+(width-30)+'" y1="'+y+'" y2="'+y+'" stroke="var(--line)"/>';w.spawns.filter(e=>e.lane===lane).forEach(e=>{const unit=E[e.enemy],count=w.spawns.filter(a=>a.lane===lane&&a.at_tick===e.at_tick).indexOf(e),cy=y-count*15;s+='<circle cx="'+x(e.at_tick)+'" cy="'+cy+'" r="'+(e.elite?7:5)+'" fill="'+(e.elite?'var(--ink)':'var(--accent)')+'"><title>'+esc(unit.name)+' · '+sec(e.at_tick)+'秒'+(e.elite?' · 精英':'')+'</title></circle>'})}return s+'<text x="'+width/2+'" y="'+(height-2)+'" text-anchor="middle">开波后时间（秒）</text></svg>';}
function waves(){const l=DATA.levels.find(l=>l.id===levelId),w=l.waves[Math.min(waveIndex,l.waves.length-1)];waveIndex=w.wave-1;return '<h2>每只怪的路线与入场时间</h2><div class="toolbar"><label>关卡 <select id="level">'+options(DATA.levels.map(l=>[l.id,l.id+' · '+l.name+' · '+l.lane_count+'路']),levelId)+'</select></label><label>波次 <select id="wave">'+options(l.waves.map((w,i)=>[i,'第'+w.wave+'波 · '+w.name]),waveIndex)+'</select></label></div><div class="chips"><span class="chip">初粮 '+l.initial_food+'</span><span class="chip">人数上限 '+l.team_cap+'</span><span class="chip">HP×'+l.hp_multiplier+'</span><span class="chip">直接编队 '+w.count+'只</span><span class="chip">含子体最多 '+w.total_entities_upper_bound+'个实体</span><span class="chip">最后出场 '+sec(w.last_spawn_tick)+'秒</span></div><div class="timeline-wrap">'+timeline(l,w)+'</div><small>来源：本轮100关草案 · 20Hz转换为秒。每点代表1只直接入场怪物，悬停查看名称；深色大点为精英。这里画的是出生时间，不是抵达基地时间。分裂子体不画成入口出生。</small>'+table(['路线','首怪（秒）','逐只怪物 → 入场秒数','相邻间隔（秒）'],w.groups.map(g=>['第'+(g.lane+1)+'路',sec(g.start_tick),g.enemy_sequence.map((id,i)=>esc(E[id].name)+' '+sec(g.start_tick+g.offset_ticks[i])).join('<br>'),g.offset_ticks.slice(1).map((t,i)=>sec(t-g.offset_ticks[i])).join(' / ')||'单只']))+'<div class="notice">编排权重合计 '+w.resolved_threat+'，初始目标 '+w.target_threat_budget+'。权重只用于设计比较，不是实战难度评分。预计总波长与通关率要在正式模型接入后测量。</div><details><summary>查看完整出场序列</summary>'+table(['时间（秒）','路线','怪物','精英'],w.spawns.map(s=>[sec(s.at_tick),'第'+(s.lane+1)+'路',esc(E[s.enemy].name),s.elite?'是':'—']))+'</details>';}
function calculate(g,e,factor){if(!g.damage)return null;let hp=Math.ceil(e.hp*factor),hits=0,dealt=0;while(dealt<hp&&hits<10000){hits++;let raw=g.damage+(g.id==='longneck'&&hits%4===0?4:0);dealt+=Math.max(1,Math.floor(raw*(100-Math.max(0,e[g.damage_type+'_resist_pct']-(g.penetration_pp||0)))/100+.5))}return {hp,hits,time:(hits-1)*g.interval_ticks/20,hit:Math.max(1,Math.floor(g.damage*(100-e[g.damage_type+'_resist_pct'])/100+.5))}}
function lab(){const g=G[selectedGuard],e=E[selectedEnemy],r=calculate(g,e,hpFactor);return '<h2>用命中次数复核克制</h2><p class="muted">只计算普通攻击对母体，长颈从第1击开始。首次命中记为0秒。目标一直在射程且可选中，不计技能、控制、敌人治疗、分裂后补刀、走位和增益。</p><div class="toolbar"><label>守卫 <select id="guard">'+options(gs.map(g=>[g.id,g.name]),selectedGuard)+'</select></label><label>目标 <select id="enemy">'+options(es.map(e=>[e.id,e.name]),selectedEnemy)+'</select></label><label>HP倍率 <input type="range" min="1" max="2" step=".01" value="'+hpFactor+'" id="factor"><span>'+n(hpFactor)+'×</span></label></div>'+(r?'<div class="panel detail">'+metric(r.hp,'目标HP（向上取整）')+metric(r.hit,'每次普通命中（已计抗性）')+metric(r.hits,'击败母体需要攻击次数')+metric(n(r.time)+'秒','首击到最后一击，非移动耗时')+'</div>':'<div class="notice">'+esc(g.name)+'没有直接攻击。'+(g.heal?'基础治疗'+g.heal+'／'+sec(g.interval_ticks)+'秒，约'+n(g.heal*20/g.interval_ticks)+'HP／秒；急救另算。':'其价值来自最多3名伙伴的普通间隔×0.8；持续覆盖时约25%攻速收益，单核阵容收益偏低。')+'</div>')+'<h3>相同目标的不同攻击者</h3>'+table(['守卫','普通命中','需要攻击次数','首击至击败（秒）'],gs.filter(g=>g.damage>0).map(g=>{const r=calculate(g,e,hpFactor);return [g.name,r.hit,r.hits,n(r.time)]}))+'<p class="muted">用滑块只改变血量，不改变移速、抗性或怪物技能。此计算器不是战斗模拟器。</p>';}
function sources(){return '<h2>先读源码与官方资料，再提出自己的数值</h2><p>检索与阅读日期：2026-11-19。GitHub引用已固定提交；BTD6采用明确版本的历史设计案例。没有直接复制外部代码或素材。</p>'+DATA.sources.map(s=>'<article class="source"><h3><a href="'+esc(s.url)+'" target="_blank" rel="noopener">'+esc(s.title)+'</a></h3><small>'+esc(s.publisher)+'</small><p>'+esc(s.observed)+'</p><p><strong>采用：</strong>'+esc(s.adapted)+'</p><p class="muted">边界：'+esc(s.limit)+'</p>'+(s.commit?'<small>固定提交 '+s.commit+'</small>':'')+'</article>').join('')+'<div class="notice"><strong>已通过：</strong>100关516波设计结构与算术检查、组队列展开一致、ID与教学顺序、恢复波降压、各路开局守位和预算。<br><strong>实装状态：</strong>已接入S5-2；正式模型、天赋、百关、存档、倍速和原生界面的自动回归见<a href="../S5-战斗重设计实装报告.md">实装报告</a>。本页底层设计检查仍保留原设计阶段状态，不代表人工体验验收。</div>';}
function render(){renderTabs();$('#content').innerHTML=({overview,guards,enemies,waves,lab,sources}[tab])();if($('#guard'))$('#guard').onchange=e=>{selectedGuard=e.target.value;render()};if($('#enemy'))$('#enemy').onchange=e=>{selectedEnemy=e.target.value;render()};if($('#level'))$('#level').onchange=e=>{levelId=e.target.value;waveIndex=0;render()};if($('#wave'))$('#wave').onchange=e=>{waveIndex=Number(e.target.value);render()};if($('#factor'))$('#factor').onchange=e=>{hpFactor=Number(e.target.value);render()};}
render();
</script></html>'''


CANVAS = r'''import {useState,useHostTheme,Stack,Row,Grid,H1,H2,H3,Text,Button,Select,Table,Stat,Callout,Divider,Link} from "cursor/canvas";
const DATA:any=__DATA__;
export default function GardenGuardBalance(){
 const theme=useHostTheme();
 const [tab,setTab]=useState("waves"); const [levelId,setLevel]=useState("G001");const [waveIndex,setWave]=useState(0);const [guard,setGuard]=useState("longneck"); const [enemy,setEnemy]=useState("shell_slime");
 const gs=DATA.spec.guardians,es=DATA.spec.enemies,E=Object.fromEntries(es.map((e:any)=>[e.id,e]));
 const level=DATA.levels.find((l:any)=>l.id===levelId),w=level.waves[Math.min(waveIndex,level.waves.length-1)];
 const sec=(t:number)=>Number((t/20).toFixed(2));const unitType=(s:string)=>({physical:"物理",arcane:"术式",none:"无伤害"} as any)[s];
 const tabs=[["waves","100关出怪"],["guards","守卫"],["enemies","怪物"],["compare","克制计算"],["sources","研究与验证"]];
 const g=gs.find((g:any)=>g.id===guard),e=E[enemy],breaks=DATA.breakpoints.filter((r:any)=>r.enemy===enemy);
 const end=Math.max(15,Math.ceil(w.last_spawn_tick/100)*5+5),x=(tick:number)=>80+720*(tick/20/end),height=80+level.lane_count*56;
 return <Stack gap={20} style={{padding:24,color:theme.text.primary,background:theme.bg.editor}}>
  <Text tone="secondary">守住萝卜田 / S5 / 2026-11-19</Text><H1>怪物、守卫与波次重设计</H1>
  <Callout tone="neutral">设计草案，尚未接入运行战斗。已展开100关516波，不代表正式模型通关或人工体验验收。</Callout>
  <Row gap={24}><Stat value="8 / 8" label="守卫／怪物形态（含子体）"/><Stat value="2–38" label="每波直接出场只数"/><Stat value="20 Hz" label="逻辑帧率"/></Row>
  <Row wrap gap={6}>{tabs.map(([id,label])=><Button key={id} variant={tab===id?"primary":"ghost"} onClick={()=>setTab(id)}>{label}</Button>)}</Row><Divider/>
  {tab==="waves"&&<Stack gap={16}><H2>各路线出生时间线</H2><Row wrap gap={12}>
   <Select value={levelId} onChange={id=>{setLevel(id);setWave(0)}} options={DATA.levels.map((l:any)=>({value:l.id,label:`${l.id} · ${l.name} · ${l.lane_count}路`}))}/>
   <Select value={String(w.wave-1)} onChange={v=>setWave(Number(v))} options={level.waves.map((w:any,i:number)=>({value:String(i),label:`第${w.wave}波 · ${w.name}`}))}/>
  </Row><Text tone="secondary">初粮{level.initial_food} · 人数上限{level.team_cap} · HP×{level.hp_multiplier} · 直接编队{w.count}只 · 含子体实体上限{w.total_entities_upper_bound}</Text>
  <svg viewBox={`0 0 840 ${height}`} role="img" aria-label="横轴为开波后秒数，纵轴为路线" style={{width:"100%",minHeight:160}}>
   {Array.from({length:Math.floor(end/5)+1},(_,i)=>i*5).map(t=><g key={t}><line x1={x(t*20)} x2={x(t*20)} y1={16} y2={height-40} stroke={theme.stroke.tertiary}/><text x={x(t*20)} y={height-22} textAnchor="middle" fill={theme.text.secondary} fontSize={11}>{t}s</text></g>)}
   {Array.from({length:level.lane_count},(_,i)=>i).map(lane=><g key={lane}><text x={4} y={43+lane*56} fontSize={12} fill={theme.text.secondary}>第{lane+1}路</text><line x1={80} x2={800} y1={40+lane*56} y2={40+lane*56} stroke={theme.stroke.primary}/>{w.spawns.filter((s:any)=>s.lane===lane).map((s:any,i:number)=><circle key={i} cx={x(s.at_tick)} cy={40+lane*56} r={s.elite?7:5} fill={s.elite?theme.text.primary:theme.accent.primary}><title>{E[s.enemy].name} · {sec(s.at_tick)}秒{s.elite?" · 精英":""}</title></circle>)}</g>)}
   <text x={440} y={height-2} textAnchor="middle" fill={theme.text.secondary} fontSize={11}>开波后时间（秒）</text>
  </svg><Text tone="tertiary">来源：本轮100关草案；20Hz帧换算为秒。点为入场事件，深色大点为精英；不含分裂子体，不代表抵达基地时间。</Text>
  <Table headers={["路线","首怪（秒）","逐只怪物／入场秒数","相邻间隔（秒）"]} rows={w.groups.map((p:any)=>[`第${p.lane+1}路`,sec(p.start_tick),p.enemy_sequence.map((id:string,i:number)=>`${E[id].name} ${sec(p.start_tick+p.offset_ticks[i])}`).join("；"),p.offset_ticks.slice(1).map((t:number,i:number)=>sec(t-p.offset_ticks[i])).join(" / ")||"单只"])}/>
  <Text tone="secondary">权重合计{w.resolved_threat}，初始目标{w.target_threat_budget}。这是编排尺度，未经过正式模型拟合。</Text></Stack>}
  {tab==="guards"&&<Stack gap={16}><H2>守卫：按任务定价</H2><Text tone="secondary">零天赋、零改良、默认形态、非高地。全部守卫移速为0；范围单位为逻辑像素。</Text>
   <Table headers={["守卫","定位","粮","HP","单次攻击／治疗","间隔（秒）","范围","挡"]} rows={gs.map((g:any)=>[g.name,g.role,g.cost,g.hp,g.heal?`治疗${g.heal}`:`${g.damage} ${unitType(g.damage_type)}`,sec(g.interval_ticks),g.radius,g.block])}/>
   <Select value={guard} onChange={setGuard} options={gs.map((g:any)=>({value:g.id,label:g.name}))}/><Grid columns={2} gap={24}><Stack gap={8}><H3>{g.skill.name}</H3><Text>{g.skill.trigger}</Text></Stack><Stack gap={8}><Text>{g.strength}</Text><Text tone="secondary">需要队友补足：{g.weakness}</Text></Stack></Grid></Stack>}
  {tab==="enemies"&&<Stack gap={16}><H2>怪物：让识别与克制有价值</H2><Table headers={["怪物","任务","HP","移速（像素/秒）","攻击","间隔（秒）","物抗／术抗","漏"]} rows={es.map((e:any)=>[e.name,e.role,e.hp,e.charge_speed?`${e.speed}→${e.charge_speed}`:e.burrow_speed?`${e.speed}／地下${e.burrow_speed}`:e.speed,e.damage,sec(e.interval_ticks),`${e.physical_resist_pct}%／${e.arcane_resist_pct}%`,e.leak])}/>
   <Select value={enemy} onChange={setEnemy} options={es.map((e:any)=>({value:e.id,label:e.name}))}/><H3>{e.name}</H3><Text>{e.skill}</Text><Text tone="secondary">应对：{e.counter}</Text></Stack>}
  {tab==="compare"&&<Stack gap={16}><H2>同一目标的命中临界值</H2><Select value={enemy} onChange={setEnemy} options={es.map((e:any)=>({value:e.id,label:e.name}))}/><Table headers={["攻击者","普通命中（已计抗性）","击败母体攻击次数","首击到最后一击（秒）"]} rows={breaks.map((r:any)=>[gs.find((g:any)=>g.id===r.guardian).name,r.damage_per_normal_hit,r.attacks_to_defeat_parent,r.time_from_first_hit_seconds])}/><Text tone="secondary">1倍HP，无增益；首击立即发生，长颈从计数1开始。不含技能、治疗、分裂后补刀、走位和控制。这是算术比较，非战斗模拟器。</Text><Text>普通史莱姆由长颈3击处理；重甲由潮汐10击、长颈16击处理；蜗牛由长颈5击处理。不同攻击来源各有任务。</Text></Stack>}
  {tab==="sources"&&<Stack gap={16}><H2>阅读记录与设计边界</H2>{DATA.sources.map((s:any)=><Stack key={s.id} gap={6}><Link href={s.url}>{s.title}</Link><Text>{s.observed}</Text><Text tone="secondary">采用：{s.adapted}</Text><Text tone="tertiary">边界：{s.limit}</Text><Divider/></Stack>)}<Text>已完成100关516波结构与算术检查。正式Godot接入、全套天赋映射、两套阵容全关验证及存档回放尚待完成。</Text></Stack>}
 </Stack>;
}
'''


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--canvas", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = json.dumps(bundle(),ensure_ascii=False,separators=(",",":"))
    targets = [(HERE/"review.html", HTML.replace("__DATA__", data.replace("</", "<\\/")))]
    if args.canvas:
        targets.append((args.canvas, CANVAS.replace("__DATA__", data)))
    for path, text in targets:
        if args.check:
            assert path.read_text(encoding="utf-8") == text, f"stale review: {path}"
        else:
            path.write_text(text,encoding="utf-8")
        print(path)


if __name__ == "__main__":
    main()
