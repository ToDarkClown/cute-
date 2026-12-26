/* Explicit V5 inspector, never re-label an older battle as a V5 pass. */
function renderV5Ledger(host, proj) {
  const p=proj.trialV5, v=p.trial_v5, m=v.map, qa=proj.v5Receipts || {};
  const panel=cl(el('div'),'rule-diff-card');
  panel.dataset.version='v5';
  const line=(label,value)=>panel.append(el('div',label+'：'+String(value)));
  const details=(label,data)=>{
    const d=el('details');d.append(el('summary',label));
    const pre=el('pre',JSON.stringify(data,null,2));pre.style.whiteSpace='pre-wrap'; d.append(pre);panel.append(d);
  };
  panel.append(el('strong','V5 · 本图真实参数与验证'));
  const r=m.route_metrics;
  line('地图',[m.slot,r?'实际主路 '+(r.steps)+' 步':'沿用原道路',m.geometry_changed?'派生几何':'',v.challenge?'手操挑战':''].filter(Boolean).join(' · '));
  line('2粮封格',(m.prior_effective_seals || []).join('、')+' → '+m.seals.join('、'));
  line('各波直接来敌',v.wave_counts.join(' / '));
  if(v.boss) line('真实首领',v.boss.effective_hp+' HP · 移速 '+v.boss.effective_speed+'（原始×'+v.boss.speed_multiplier+'） · W'+v.boss.boss_wave+' 出场、W'+v.boss.cleanup_wave+' 清尾');
  if(p.trial_v4.outpost) line('前哨',p.trial_v4.outpost.condition+'，另得 '+p.trial_v4.outpost.reward_coins+' 模拟金币');
  if(r)details('逐路行程、护送停靠与预警',r);
  line('进化',v.growth.cost_each+'粮 / 阶；攻击或治疗 '+v.growth.power_pct.join('/').replaceAll('/','% / ')+'%；范围按角色与高地单列');
  line('种田',proj.v5Crop?'首收 1/1；后续作物本体 '+proj.v5Crop.v4.join('/')+' → '+proj.v5Crop.v5.join('/')+'，天赋/地形另列':'未载入本图折算');
  details('八伙伴真实基础、一进、二进平地和高地射程',v.actor_stages);
  line('可见体量','鸡太美为标尺 · 进化 '+v.appearance.tier_scale.join(' / ')+' 倍');
  line('宝物','95% 为 100–600 模拟金币，四格合一份；战斗粮单独记账');
  details('本图封格取舍与免费替代',m.changes);
  if(proj.v5Awards)details('每个宝物的固定UID、占格与实际金币',proj.v5Awards);
  if(proj.expWaves)details('试验怪潮（不替代原波）',{theme:proj.expWaves.theme,intent:proj.expWaves.intent,burn_stagger:proj.expWaves.burn_stagger,revision:proj.expWaves.wave_experiment});
  if(qa.status==='matched'){
    line('实测来源','同候选 + 同规则指纹；模型、实窗、压力分列');
    const normal=qa.normal_grain || {};
    line('常规主动策略',normal.active_wins===undefined?'未验证':String(normal.active_wins)+' 胜 / '+String(normal.active_losses ?? 0)+' 负（同图同规则的常规策略）');
    const challenge=qa.challenge_grain || {};
    line('挑战专项策略',challenge.active_wins===undefined?'未验证':String(challenge.active_wins)+' 胜 / '+String(challenge.active_defeats ?? 0)+' 负；不并入常规胜率');
    if(challenge.winning_profiles?.length) line('专项合法胜法',challenge.winning_profiles.join(' / '));
    const budget=(qa.model || []).filter(x=>x.suite==='budget');
    line('成长预算对照',budget.length?budget.length+' 组；见各预算实际波次记录，不计入常规胜率':'未验证');
    line('故意失守',String(normal.intentional_losses ?? (qa.intentional || []).length)+' 局（仅验证失败路径）');
    for(const run of (qa.model || [])){
      const ledger=(run.waves || []).map(w=>{const l=w.ledger || {};return 'W'+w.wave+' 开局'+(l.opening??'–')+' 收成+'+(l.harvest??'–')+' 招募-'+(l.recruit??'–')+' 开地-'+(l.unseal??'–')+' 一进-'+(l.E1??'–')+' 二进-'+(l.E2??'–')+' 技能-'+(l.tools??'–')+' 其余'+(l.other_net??'–')+' → '+(l.closing??'–')+'粮';});
      details((run.profile || run.suite)+'：'+(run.outcome==='victory'?'胜':run.outcome==='defeat'?'负':run.outcome)+' · 仓'+String(run.hp??'–')+' · 首进W'+String(run.e1_first_wave??'–')+' / 二进W'+String(run.e2_first_wave??'–'),{ledger,route_triggers:run.route_triggers_by_tier,leaks:run.leaks_total,evidence:run.path});
    }
    if(qa.intentional?.length) details('故意失守（不计主动胜率）',qa.intentional.map(x=>({profile:x.profile,outcome:x.outcome,path:x.path})));
    for(const variant of Object.values(qa.comparisons || {}))details('专项对照 · '+variant.variant+'（不计默认地图胜率）',variant);
    for(const run of Object.values(qa.superseded_experiments || {}))details('已替换的实验潮 · 失败原始证据（不计本版）',run);
    for(const run of Object.values(qa.historical || {}))details('V4 历史真实对照 · '+run.variant+'（不计 V5 战绩）',run);
    details('原生窗口',qa.native || []);
    details('18/24人密集压力',qa.pressure || []);
    details('可复核证据',qa.evidence || []);
  }else line('V5 实测','尚无与本候选及当前规则指纹匹配的回执；V4记录仅在历史版展示');
  const person=(v.source_id || m.slot)==='Q20-A';
  line('项目方本人试玩',person?'项目方明示 Q20-A 正常通关，反馈“不算太难”；保留机器失败记录。人审未提供精确局签名，不能计入本版机器胜率。':'未确认此候选有效版本的人审');
  line('未验证',qa.status==='matched'?'未列出的档位、实窗、性能、专项策略不得推为已验':'尚未匹配本图有效规则回执');
  host.append(panel);
}
