/* M6/M7 production wall. Render real frozen records only; don't turn planner placeholders into playable maps. */
const m67={rows:[],filtered:[],selected:new Set(),queue:[],active:0,canvases:new Map(),observer:null,detail:null,generation:0};
function m67Btn(label,action){const b=el('button',label);b.type='button';b.onclick=action;return b;}
function m67Meta(s){$('m67Status').textContent=s;}
const m67Difficulty={teaching:'教学',normal:'常规',relief:'轻松',tactical:'战术',challenge:'挑战',manual_challenge:'手操挑战',boss:'首领'};
function m67RowText(r){
 return [r.id, names[r.region] || '区域待定',goalNames[r.kind] || ({harvest:"订单收获",survive:"守住仓库"})[r.kind] || r.kind || '目标待定',m67Difficulty[r.difficulty] || r.difficulty || '难度待定'].join(' · ');
}
async function openM67(){
 if(!$('m67Board').open)$('m67Board').showModal();
 try{
  const m=await api('m67/list');m67.rows=m.rows;opts("m67SavedBatch",(m.checkpoints||[]).map(x=>[x.event_id,x.label+" · "+new Date(Number(x.event_id.slice(0,-6))).toLocaleString()]));
  $('m67Count').textContent=m.registered+' / '+m.slots+' 已生产注册；不是实战通过数';
  m67Meta(m.scope==='review only; no formal campaign writes'?'隔离源 · 不写正式关表 · 不启动 Godot':'隔离审核');
  renderM67Wall();
 }catch(e){m67Meta('读取失败：'+e.message);}
}
function m67Filters(){
 const region=$('m67Region').value, mech=$('m67Kind').value, size=+$('m67Span').value;
 const first=Math.max(1,Math.min(300,Number($('m67First').value)||1)),last=Math.min(300,first+size-1);
 const fun=$('m67Fun').checked, verdict=$('m67Verdict').value;
 return m67.rows.filter(r=>+r.id.slice(1)>=first && +r.id.slice(1)<=last && (!region || r.region===region) && (!mech || r.kind===mech) && (!fun || r.fun) && (!verdict || (verdict==='pending' ? !(r.current_notes||[]).length : (r.current_notes||[]).some(n=>n.verdict===verdict))));
}
function renderM67Wall(){
 m67.generation++;m67.observer?.disconnect();m67.queue=[];m67.canvases.clear();
 m67.filtered=m67Filters();
 const wall=$('m67Wall');wall.replaceChildren();
 $('m67Display').textContent='筛选 '+m67.filtered.length+' 关；选择最多四张进行实景并排对比';
 const marker=$('m67Blind').checked;
 m67.observer=new IntersectionObserver(entries=>{
  for(const entry of entries){if(!entry.isIntersecting)continue;const r=entry.target._m67row;
   m67.observer.unobserve(entry.target); if(!r||r.source==='planned_only')continue;
   m67.queue.push({row:r, cv:entry.target, stamp:m67.generation});
  } drainM67();
 },{root:$('m67Scroll'),rootMargin:'160px'});
 for(const r of m67.filtered){
  const card=cl(el('article'),'m67-card');
  const title=el('strong',marker?'地图 '+String(wall.children.length+1).padStart(3,'0'):m67RowText(r));
  if(r.source==='planned_only'){
   card.append(title,cl(el('div','规划占位 · 尚无生产候选'),'m67-placeholder'));
  }else{
   const cv=el('canvas');cv.width=288;cv.height=162;cv._m67row=r;cv.classList.add('m67-pending-image');cv.title='真实冻结图 · 点击详情';
   cv.onclick=()=>m67OpenDetail(r);card.append(title,cv);
   const line=marker?'无标题盲看 · 隔离实景':(r.source==='review_branch'?'审图分支（非主索引）':'已生产')+' · '+r.wave_count+' 波 / '+r.wave_totals.join('/')+' 只';
   card.append(el('small',line));
   if(!marker && r.road_nearest?.length)card.append(el('small','道路近似 '+r.road_nearest[0].id+' · '+Math.round(r.road_nearest[0].score*100)+'%（待人工判断）'));
   if(!marker && r.tactical_screen?.nearest_id)card.append(el('small','战术参照 '+r.tactical_screen.nearest_id+' · '+Math.round(100*(r.tactical_screen.tactical_similarity||0))+'%'));
   if(!marker && r.source!=='review_branch')card.append(el('small','相同景物组合 '+r.same_scene+' 张 · 相同逐波阵容 '+r.same_composition+' 张'));
   if(!marker && r.notes?.length)card.append(cl(el('small','人审记录 '+r.notes.length+' 条 · 本版 '+(r.current_notes?.at(-1)?.verdict||'待审')),'m67-note-tag'));
   const cmp=el('input');cmp.type='checkbox';cmp.checked=m67.selected.has(r.id);
   cmp.onchange=()=>{if(cmp.checked && m67.selected.size>=4){cmp.checked=false;return m67Meta('最多并排四张实图');}
      if(cmp.checked)m67.selected.add(r.id);else m67.selected.delete(r.id);};
   const lbl=el('label',' 对比');lbl.prepend(cmp);
   card.append(lbl,m67Btn('详情',()=>m67OpenDetail(r)));
   m67.observer.observe(cv);
  } wall.append(card);
 }
 if(!m67.filtered.length)wall.append(el('p','暂无匹配关卡'));
}
async function drainM67(){
 while(m67.active<4 && m67.queue.length){
  const req=m67.queue.shift();if(req.stamp!==m67.generation)continue;m67.active++;
  (async()=>{
    try{
      const x=await api('m67/thumb?g='+req.row.id+(req.row.revision?'&revision='+encodeURIComponent(req.row.revision):''));
      if(req.stamp===m67.generation && req.cv.isConnected){
        m67.canvases.set(req.cv,x.data);drawM67(req.cv,x.data);
      }
    }catch(e){if(req.cv.isConnected){req.cv.title=e.message;req.cv.replaceWith(el('small','读取失败：'+e.message));}}
    finally{m67.active--;drainM67();}
  })();
 }
}
function drawM67(cv,data){cv.classList.remove('m67-pending-image');drawMap(cv,data,{mini:true,blindMode:$('m67Blind').checked,layers:{realScene:true,arrows:!$('m67Blind').checked,mouths:!$('m67Blind').checked,special:!$('m67Blind').checked}});}
function repaintM67(){
 if(!$('m67Board')?.open)return;
 for(const [cv,d] of m67.canvases){
  if(!cv.isConnected){m67.canvases.delete(cv);continue;}
  const vis=cv.getBoundingClientRect(),frame=$('m67Scroll').getBoundingClientRect();
  if(vis.bottom>=frame.top-180 && vis.top<=frame.bottom+180)drawM67(cv,d);
 }
}
function m67Details(host,title,data){if(data==null)return;const node=detail(title,data);node.classList.add('m67-data');host.append(node);}
async function m67Detail(g,rev=null){
 const profile=$('m67Profile').value;
 const d=await api('m67/item',{level:g,profile,revision:rev});
 const host=$('m67Detail');host.hidden=false;host.replaceChildren();
 const row=d.candidate||{};
 host.append(el('h2',m67RowText(row)),el('small','候选 '+row.candidate_id+' · '+(d.registered?'生产索引':'审图分支，不覆盖主线')+' · '+profile+'档'));
 const cv=el('canvas');cv.width=960;cv.height=540;host.append(cv);m67.canvases.set(cv,d.data);drawM67(cv,d.data);
 host.append(el('p','实际逐波：'+(row.wave_totals||[]).join(' / ')+'；封地 '+(row.seals||[]).join('、')+'；优势格 '+(row.advantages||[]).join('、')));
 if(d.command){host.append(el('small','单独试玩须先关闭所有 Godot；以下仅复制命令'), el('code',d.command));}
 else host.append(el('p','尚无可用运行签名：'+(d.unverified_reason||'待集成')));
 const r=d.receipts||{};
 const ordered=[['常规自动','routine'],['挑战专项','challenge'],['资源停滞解困：付费/重开（不计胜率）','resource_recovery'],['成长档对照','growth'],['订单专项成长档 A/D（非 C 胜率）','order_budget'],['故意失守','intentional'],['人工富粮压力','pressure'],['原生窗口','native'],['引擎实载（原判定，非通关）','engine_load'],['模型加载/队列','qualification'],['历史/不匹配回执（绝不算当前成绩）','historic'],['未分类','unmatched']];
 for(const [title,key] of ordered){
   const runs=r[key]||[], wins=runs.filter(x=>x.outcome==='victory').length, losses=runs.filter(x=>x.outcome==='defeat').length, stalls=runs.filter(x=>x.outcome==='resource_stalled').length, other=runs.filter(x=>x.outcome&&!['victory','defeat','resource_stalled'].includes(x.outcome)).length;
   host.append(el('div',title+'：'+(runs.length?runs.length+' 条'+(wins+losses+stalls+other?' · '+wins+'胜/'+losses+'负'+(stalls?' / '+stalls+'资源停滞（非失败）':'')+(other?' / '+other+'未终局或待验证':''):''):'未验')));
   if(runs.length){
     if(key==='challenge'||key==='order_budget'||key==='historic'){
       const namesByFixture={m67_counterstrategy:'机制专项反制',m67_boss_counterstrategy:'首领专项反制',m67_generic_counterstrategy:'通用合法 C 策略专项',m67_support_counterstrategy:'定向正常粮战术（随机候选、无注粮）',m67_order_counterstrategy:'订单正常粮专项',m67_authored_order_recovery:'终波订单正常粮专项（漏交重试独立）',m67_fixed_counterstrategy:'逐图固定合法战术专项',m67_raid_counterstrategy:'反攻正常粮专项（真实撤援与入场）'},groups=new Map();
       for(const rr of runs.filter(x=>x.fixture&&['challenge','order_budget'].includes(x.category))){
         const label=(namesByFixture[rr.fixture]||rr.fixture)+' / '+(rr.group||'独立版本')+(rr.plan_file?' / '+rr.plan_file:'');
         if(!groups.has(label))groups.set(label,[]);
         groups.get(label).push(rr);
       }
       for(const [label,items] of groups){
         const w=items.filter(x=>x.outcome==='victory').length,l=items.filter(x=>x.outcome==='defeat').length, stall=items.filter(x=>x.outcome==='resource_stalled').length, pending=items.filter(x=>x.outcome&&!['victory','defeat','resource_stalled'].includes(x.outcome)).length;
         host.append(el('small',(key==='historic'?'历史 · ':'专项 · ')+label+'：'+w+'胜/'+l+'负'+(stall?' / '+stall+'资源停滞':'')+(pending?' / '+pending+'未终局或待验证':'')+'（'+items.length+' 条，非普通策略）'));
       }
     }
     for(const rr of runs.filter(x=>x.raid_observation)){
       m67Details(host,'反攻 '+rr.strategy+'：真实撤援/入场进度'+(rr.raid_observation.dispatch_observed?'':'（该局尚未触发拆窝）'),rr.raid_observation);
     }
     const paired=runs.find(x=>x.authored_order_resolution);
     if(paired)m67Details(host,(key==='historic'?'历史 · ':'当前 · ')+'正常订单合法胜 + 独立原战术闭合漏交重试（重试不计胜场）',paired.authored_order_resolution);
     for(const rr of runs.filter(x=>x.category==='resource_recovery')){
       const z=rr.recovery?.recovery||rr.recovery||{};
       host.append(el('small',(key==='historic'?'历史 · ':'独立解困 · ')+(rr.recovery_kind||'资源停滞')+(z.paid?' · 实际支付 '+z.paid+' 金币':'')+(z.success||rr.retry_witness_pass?' · 独立恢复验证成功':' · 未证明成功')+'；不算普通战斗胜局。'));
     }
     const resolutions=runs.filter(x=>x.qualification_resolution);
     for(const rr of resolutions){
       const p=rr.qualification_resolution;
       const kinds=[];
       if(p.observed_switch_waves?.length)kinds.push('晚切闸独立补证');
       if(p.direct_tail_witness?.length)kinds.push('直接来敌尾时重核');
       if(p.order_retry_resolution)kinds.push('终波订单漏交重试独立补证');
       const label=kinds.join(' / ')||'独立资格证据';
       host.append(el('small',(rr.matched_current?label+'通过':'历史 '+label+'，不计当前')+'；原资格失败证据仍保留。'));
       m67Details(host,label+'：原失败与补证依据（非通关）',{...p,original_gate_failures:rr.original_gate_failures});
     }
     m67Details(host,title+' 原始回执与有效判定',runs);
   }
 }
 m67Details(host,'运行签名与成长档／可招募伙伴', {effective_id:d.effective_id,runtime:d.runtime});
 m67Details(host,'逐波敌种、时刻及实际目标', {wave_counts:row.wave_counts,wave_family:row.wave_family,waves_sha:row.waves_sha,wave:d.data.wave,goal:d.data.goal});
 m67Details(host,'源、路形、优势位、封位、景群、拒绝理由', {generation:d.production_record,geometry:d.data.route,scene_groups:d.data.scene.groups,report:d.data.report});
 if(row.fun_review?.candidate)host.append(el('small','趣味轮廓候选：'+row.fun_review.family+' · 人工辨识度待试玩判断'));
 m67Details(host,'战术去重、景群与逐波编排',{geometry:row.tactical_screen,tactics:row.tactical_signature,wave_families:row.wave_families,scenery:row.scene_fingerprint});
 if(d.runtime?.growth_plan)m67Details(host,'本档实际成长预算（不是战斗胜局）',d.runtime.growth_plan);
 if(d.separate_references?.controlled_Q_fixture)m67Details(host,'独立参照：Q 图 16 路线分层夹具（不算本关战绩）',d.separate_references.controlled_Q_fixture);
 if(d.separate_references?.live_checkpoint_chain)m67Details(host,'独立参照：连续模拟档实跑（不计快速 A/C/D 战绩）',d.separate_references.live_checkpoint_chain);
 if(d.separate_references?.objective_boundaries){
   const b=d.separate_references.objective_boundaries;
   if(b.current.length)m67Details(host,'独立目标验收：订单/前哨领取（非普通胜率）',b.current);
   if(b.live.length)m67Details(host,'真实隔离连续档：宝物首次领取与重玩（非 C 胜率）',b.live);
   if(b.historic.length)m67Details(host,'历史目标验收（签名或档位不同，非当前胜率）',b.historic);
 }
 const annotations=(d.history||[]).filter(x=>x.action==='note');
 m67Details(host,'人工收藏 / 淘汰 / 推荐 / 待改 / 实玩记录（旧版本保留）',annotations);
 const select=el('select');for(const [v,l] of [['favorite','收藏'],['recommend','推荐'],['reject','淘汰'],['revise','待修改'],['keep','保留'],['human_pass','本人实际通关'],['human_fail','本人实际失利']]){const opt=el('option',l);opt.value=v;select.append(opt);}
 const input=el('textarea');input.placeholder='亲自试玩与审图记录；明确档位、实际签名、所用操作，不替机器作证';
 host.append(select,input,m67Btn('追加人审记录',async()=>{
  try{await api('m67/note',{level:g,revision:rev,profile,verdict:select.value,comment:input.value,expected_sha:row.candidate_sha,expected_effective:d.effective_id});m67Meta('已追加记录，历史不覆盖');await m67Detail(g,rev);}catch(e){m67Meta(e.message);}
 }));
 const edit=el('select');for(const [v,l] of [['full','全图新候选'],['scene','仅景群'],['treasure','仅宝物'],['seal','仅封格'],['atmosphere','仅氛围']]){const opt=el('option',l);opt.value=v;edit.append(opt);}
 const itr=el('input');itr.type='number';itr.min='1';itr.max='999999';itr.value='1';
 host.append(el('h3','生成新分支（不自动替换、不继承战绩）'),edit,itr,m67Btn('生成并校验',async()=>{
  try{m67Meta('后台正在生成隔离候选；不启动游戏');const x=await job('m67/generate',{level:g,revision:rev,layer:edit.value,iteration:Number(itr.value),expected_sha:row.candidate_sha});await m67Detail(g,x.revision);m67Meta('新分支已生成；待重新实战');}catch(e){m67Meta('生成被拒，原图保留：'+e.message);}
 }));
 if(rev)host.append(m67Btn('在审核墙选用此分支',async()=>{await api('m67/select',{level:g,revision:rev});await openM67();m67Meta('审核视图已切换，主线索引未变');}));
 host.append(m67Btn('审核视图恢复生产版',async()=>{await api('m67/select',{level:g,revision:null});await openM67();await m67Detail(g,null);}));
 for(const event of (d.history||[]).filter(x=>x.action==='generate')){
  host.append(m67Btn('回看 '+event.layer+' '+event.revision.slice(-17,-5),()=>m67Detail(g,event.revision)));
 }
 $('m67Scroll').scrollTo({top:0,behavior:'smooth'});m67.detail={g,rev};
}
async function m67OpenDetail(r){
 try{await m67Detail(r.id,r.revision||null);}catch(e){m67Meta(e.message);}
}
async function m67Compare(){
 const ids=[...m67.selected];if(ids.length<2){m67Meta('请勾选两到四张实图');return;}
 const host=$('m67Detail');host.hidden=false;host.replaceChildren(el('h2','同章节 / 跨章节并排实景'));
 const grid=cl(el('div'),'m67-compare');
 host.append(grid);
 for(const id of ids){
   const r=m67.rows.find(a=>a.id===id);
   if(!r || r.source==='planned_only')continue;
   const x=await api('m67/thumb?g='+id+(r.revision?'&revision='+encodeURIComponent(r.revision):''));
   const wrap=el('article'),cv=el('canvas');cv.width=768;cv.height=432;wrap.append(el('h3',$('m67Blind').checked?'盲看':m67RowText(r)),cv,el('small',r.wave_count+' 波 · '+r.wave_totals.join('/')+' · 封位 '+r.seals.join(',')));
   grid.append(wrap);m67.canvases.set(cv,x.data);drawM67(cv,x.data);
 }
 $('m67Scroll').scrollTo({top:0,behavior:'smooth'});
}
function installM67(){
 $('modeM67').onclick=openM67;
 $('m67Close').onclick=()=>$('m67Board').close();
 $('m67Refresh').onclick=openM67;
 $('m67Checkpoint').onclick=async()=>{try{await api('m67/checkpoint',{label:$('m67CheckpointName').value});await openM67();m67Meta('批次审图视图已保存；不写生产索引');}catch(e){m67Meta(e.message);}};
 $('m67Rollback').onclick=async()=>{try{await api('m67/rollback',{event_id:$('m67SavedBatch').value});await openM67();m67Meta('审核批次已恢复，旧分支与标注仍保留');}catch(e){m67Meta(e.message);}};
 $('m67Compare').onclick=()=>m67Compare().catch(e=>m67Meta(e.message));
 $('m67DetailClose').onclick=()=>{$('m67Detail').hidden=true;m67.detail=null;};
 for(const id of ['m67Region','m67Kind','m67Span','m67First','m67Fun','m67Blind','m67Verdict'])$(id).onchange=()=>renderM67Wall();
 $('m67Profile').onchange=()=>{if(m67.detail)m67Detail(m67.detail.g,m67.detail.rev).catch(e=>m67Meta(e.message));};
 for(const [id,d] of [['m67Prev',-1],['m67Next',1]])$(id).onclick=()=>{const size=+$('m67Span').value;$('m67First').value=Math.max(1,Math.min(300,Number($('m67First').value)+d*size));renderM67Wall();};
}
