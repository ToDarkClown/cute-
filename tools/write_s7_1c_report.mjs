import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const design = path.join(root, 'design/garden-guard');
const evidence = path.join(design, 's7-1c-evidence');
const read = (file) => JSON.parse(fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, ''));
const write = (file, content) => fs.writeFileSync(path.join(design, file), content);
const check = (folder, name) => read(path.join(evidence, folder, `${name}.json`));
const econ = read(path.join(root, 'game/data/economy_v3.json'));
const growthConfig = read(path.join(root, 'game/data/s7_1c_growth.json'));
const growth = check('checks', 's7_1c_growth_test');
const bug = check('checks', 's7_1c_g009_test');
const beforeBug = check('before', 's7_1c_g009_test');
const campaign = check('calibration-before', 'g099');
const hard = check('hard', 's7_1c_strategy_test');
const balance = check('calibration-before', 'cross-map');
const campaignAfter = check('campaign', 's7_1c_strategy_test');
const focused = check('calibration-after', 's7_1c_strategy_test');
const recoveryFile = path.join(evidence, 'recovery', 's7_1c_strategy_test.json');
const confirmedRecovery = fs.existsSync(recoveryFile) ? read(recoveryFile) : { traces: [] };
const ui = check('ui', 's7_1c_growth_ui_test');
const baselineShopFile = path.join(evidence, 'before', 's5_shop_test.json');
const baselineShopLog = path.join(evidence, 'before', 's5_shop_test.engine.log');
const checks = fs.readdirSync(path.join(evidence, 'checks')).filter((file) => file.endsWith('.json'))
  .map((file) => ({ name: file.slice(0, -5), ...check('checks', file.slice(0, -5)) }))
  .filter((run) => Array.isArray(run.failures));
const currentShop = checks.find((run) => run.name === 's5_shop_test');
const baselineShop = fs.existsSync(baselineShopFile) ? read(baselineShopFile) : null;
const sameShopFailures = Boolean(currentShop && baselineShop && JSON.stringify(currentShop.failures) === JSON.stringify(baselineShop.failures));
const baselineLines = fs.existsSync(baselineShopLog) ? fs.readFileSync(baselineShopLog, 'utf8').split(/\r?\n/) : [];
const repeatedShopFailures = currentShop?.failures.filter((failure) => baselineLines.includes(`ERROR: ${failure}`)).length ?? 0;
const shopConclusion = sameShopFailures ? '在原始 HEAD 复跑得到相同失败。' : repeatedShopFailures > 0
  ? `原始 HEAD 在时限内复现 ${repeatedShopFailures} 条，余下 ${currentShop.failures.length - repeatedShopFailures} 条待归因。`
  : '按未通过记录。';
const shopStatus = currentShop?.failures.length
  ? `商城可见回归有 ${currentShop.failures.length} 条断言失败。${shopConclusion} [当前证据](s7-1c-evidence/checks/s5_shop_test.json)${baselineLines.length ? ' · [原始基线日志](s7-1c-evidence/before/s5_shop_test.engine.log)' : ''}`
  : '';
if (![campaign, hard, balance, focused].every((run) => run.complete)) throw new Error('Required campaign evidence is incomplete.');
const catalog = growth.evidence.catalog;
const talents = catalog.filter((item) => item.kind === 'talents');
const quotes = Object.entries(econ.campaign).filter(([id]) => /^G\d{3}$/.test(id));
const first = quotes.reduce((total, [, row]) => total + row.first + row.chapter_end, 0);
const initial = econ.opening + first;
const replayTotal = quotes.reduce((total, [, row]) => total + row.replay, 0);
const base = talents.reduce((total, item) => total + item.levels[0].cost, 0);
const advanced = growth.evidence.totals.talents - base;
const plots = econ.plots.reduce((total, price) => total + price, 0);
const total = growth.evidence.totals.talents + growth.evidence.totals.partners + growth.evidence.totals.garden + plots;
const tiers = talents.reduce((total, item) => total + item.levels.length, 0);
const legacy = talents.filter((item) => item.legacy).length;
const keyOf = (row) => `${row.level}/${row.profile}/${row.policy}`;
const combined = new Map([...campaign.traces, ...hard.traces, ...balance.traces].map((row) => [keyOf(row), { ...row, revision: '首轮' }]));
for (const row of [...campaignAfter.traces, ...focused.traces, ...confirmedRecovery.traces]) combined.set(keyOf(row), { ...row, revision: '收敛后' });
const data = [...combined.values()];
const normal = combined.get('G099/C/mixed');
const loss = campaign.traces.find((row) => row.level === 'G099' && row.outcome === 'defeat' && row.loss_quote > 0);
const replay = econ.campaign.G099.replay;
const first99 = econ.campaign.G099.first + econ.campaign.G099.chapter_end;
const normalPerMinute = Math.round(replay * 60 / normal.seconds);
const perMinute = (amount, seconds) => seconds > 0 ? Math.round(amount * 60 / seconds) : 0;
const losses = growth.evidence.defeat;
const farm = growth.evidence.crops.find((crop) => crop.id === 'daikon');
const farming = (beds, seconds, payment) => beds * 3600 / seconds * payment;
const arcade = growth.evidence.skill_game;
const shop = growth.evidence.shop_examples;
const collection = shop.reduce((cost, item) => cost + item.price, 0);
const money = (value) => Math.round(value).toLocaleString('en-US');
const decimal = (value) => value.toLocaleString('en-US', { maximumFractionDigits: 1 });
const hardLosses = hard.traces.map((row) => combined.get(keyOf(row))).filter((row) => row.outcome !== 'victory').map((row) => row.level);
const recovery = combined.get('G099/C/mixed_recovery');
const recoverySetup = recovery.actions.some((action) => action.action === 'fixture_front_loss')
  ? '在首波第 220 帧注入致命伤害，沿原战斗循环补位'
  : '令大嘴首波以 1 点生命开始';
const g099Longneck = combined.get('G099/E/longneck');
const newCrop = normal.actions.find((action) => action.action === 'harvest' && action.wave > 1);
const kind = (result) => ({ victory: '胜利', defeat: '战败' })[result] ?? result;

const profiles = Object.fromEntries(campaign.traces.filter((row) => row.level === 'G099' && row.policy === 'mixed')
  .map((row) => [row.profile, row.growth]));
const runs = data.map((row) => ({
  level: row.level, profile: row.profile, policy: row.policy, outcome: row.outcome, alive: row.alive, revision: row.revision,
  start_food: row.start_food, first_harvest: row.actions.find((action) => action.action === 'harvest'),
  food_sources: row.food_sources, wave_one: row.waves[0], wave_two: row.waves[1],
  hp: row.hp, basket_hp: row.basket_hp, leaks: row.leaks, elapsed_seconds: row.seconds,
  casualties: Object.values(row.deaths), spending: row.growth.spent, growth: row.growth,
  ...(row.loss_quote === undefined ? {} : { loss_quote: row.loss_quote, replay_quote: row.replay_quote, kills: row.kills }),
}));
write('S7-主线成长测试档案.json', JSON.stringify({
  version: 1, compiled_from: '正式目录、S7-1C 购买与出征入口', isolated: true,
  profile_basis: '以 G099 前自然首通及章节收入为预算基准；G 为明确越级压力档',
  profiles, runs, evidence: ['s7-1c-evidence/calibration-before/g099.json', 's7-1c-evidence/hard/s7_1c_strategy_test.json',
    's7-1c-evidence/calibration-before/cross-map.json', 's7-1c-evidence/campaign/s7_1c_strategy_test.json',
    's7-1c-evidence/calibration-after/s7_1c_strategy_test.json', 's7-1c-evidence/recovery/s7_1c_strategy_test.json'],
}, null, 2) + '\n');

const budgets = [
  ['主线为主', initial, 0, 0, '只计算前 100 关首通与初始金币'],
  ['主线加少量小院', initial + 40 * farm.coins, 0, 0, '白萝卜手动收获 40 株，使用基础小院'],
  ['先投资小院', initial + 160 * (farm.coins + 10), 0, econ.plots[0] + 4500 + 5200, '两块田，各收割 80 株；滴灌、丰收各一级'],
  ['主线加技巧小游戏', initial + 30 * arcade.coins, 0, 0, `30 局用计价夹具的 ${arcade.credit} 有效分和 ${arcade.seconds} 秒计算`],
  ['收藏优先', initial, collection, 0, `商城示例五项，按真实定价合计 ${money(collection)}`],
  ['长期全养成', initial + replayTotal, 0, total, '加计全部正式关各正常重玩一次，成长目标为全部满级'],
];
const built = (id) => catalog.find((item) => item.id === id);
const upgrades = ['irrigation', 'cultivation', 'storage', 'caretaker'].flatMap((id) =>
  built(id).levels.map((level, index) => {
    const rank = index + 1;
    let previous;
    let current;
    let context;
    if (id === 'irrigation') {
      previous = farming(4, farm.seconds - level.effects.seconds * index, farm.coins);
      current = farming(4, farm.seconds - level.effects.seconds * rank, farm.coins);
      context = '四田白萝卜，连续手动收种';
    } else if (id === 'cultivation') {
      previous = farming(4, farm.seconds, farm.coins + level.effects.coins * index);
      current = farming(4, farm.seconds, farm.coins + level.effects.coins * rank);
      context = '四田白萝卜，基础时间，连续手动收种';
    } else if (id === 'storage') {
      previous = 4 * 5 * farm.coins * rank;
      current = 4 * 5 * farm.coins * (rank + 1);
      context = '四田白萝卜，每 12 分钟集中收种';
    } else {
      previous = 4 * level.effects.auto * index * farm.coins;
      current = 4 * level.effects.auto * rank * farm.coins;
      context = '四田白萝卜，按持续补充额度，自动收种';
    }
    return [built(id).name, rank, level.cost, previous, current, current - previous, level.cost / (current - previous), context];
  }));

write('S7-1C-成长经济与战败奖励核算.md', `# S7-1C 成长经济与战败奖励核算

初始金币 ${money(econ.opening)}。百关首通与章末共 ${money(first)}，各重玩一次另有 ${money(replayTotal)}。前两区首通预算合计 ${money(initial)}。正式零天赋、正常等档案使用逐关实际奖励价目表。

## 成长支出与参考行为

- 基础等级 ${money(base)}，后续天赋等级 ${money(advanced)}，伙伴专精 ${money(growth.evidence.totals.partners)}，小院设施 ${money(growth.evidence.totals.garden)}，田地 ${money(plots)}。共 ${money(total)}。装扮与家具另记。
${budgets.map(([name, income, shopping, building, assumptions]) => `- **${name}**。可用 ${money(income)}，示例收藏 ${money(shopping)}，建设或满级目标 ${money(building)}，相抵后 ${money(income - shopping - building)}。${assumptions}。`).join('\n')}

G099 正常均衡档仅使用此前首通和初始金币，实际买入 ${normal.growth.purchases.length} 次、消费 ${money(normal.growth.spent)}。各参考行为不把随机机台、卡包或大奖收入计入主线预算。样本中的技巧局按正式规则计价，常规技巧收入上限为 ${econ.arcade_rate} 金币/分钟，个别里程碑一次性奖励另计。该技巧局假定 ${arcade.credit} 有效分，${arcade.seconds} 秒得 ${arcade.coins}，用于估算而非玩家均值。

## 战败奖励

正式 V2 主线按重玩金币定价。奖励为重玩价的 ${growthConfig.defeat.payout_cap_pct}% 乘完成度后向下取整。完成度按已完成波数占 60%、击败数占 40%。击败数分母含编队中裂变敌人的子怪上界。开局退出、无击杀、隔离试玩、样板或已结算场次没有正式补偿。

G099 首通 ${first99}，重玩 ${replay}。正常 C 档用时 ${decimal(normal.seconds)} 秒，按相同打法重玩约 ${normalPerMinute} 金币/分钟。无贡献夹具为 ${losses.zero}；首波击败 3 只为 ${losses.early}；完成五波的高进度夹具为 ${losses.late}。${loss ? `实打的 ${loss.profile} 档 ${loss.policy} 战败用时 ${decimal(loss.seconds)} 秒，报价 ${loss.loss_quote}，约 ${perMinute(loss.loss_quote, loss.seconds)} 金币/分钟。` : ''}主线失败的金币与通关不共发，不写入首通、守卫和章节奖励。

本阶段的收入样本来自固定种子与自动策略。300 关长期收入、不同熟练度和人工试错时间需要随正式内容继续校准。逐级生产投资回报与战斗失败轨迹见 [综合审阅](S7-1C-永久成长体系审阅.html)。
`);

write('S7-1C-永久成长体系重构报告.md', `# S7-1C 永久成长体系重构报告

已实装 ${talents.length} 个战斗天赋节点与 ${tiers} 次天赋购买、八名守卫各三星专精、四类小院生产设施、成长旅程与战败补偿。全成长按统一钱包结算，共 ${money(total)} 金币。正式百关及 G099 的 S7-1B 关卡内容沿用当前目录。完整逐级目录、模拟记录和截图可在 [综合 HTML 审阅](S7-1C-永久成长体系审阅.html) 中查看。

## 已实装与工程验收

- **G009 结算。** 在正式 G009 的全守卫零天赋档快进最后一波，部署萝卜猫并给存活守卫叠加两种护盾。部分旧护盾被消耗后，最后一只怪物死亡导致旧版保存器报「${beforeBug.save_errors.join('、')}」。父类先归零显示护盾，子类护盾池稍后清理。本轮把最终发布延后到护盾清理及生命恢复之后，战报与金币同事务提交。改后 ${bug.assertions} 条断言，${bug.failures.length} 失败，首通 ${bug.coins} 金币仅支付一次。确定性回归覆盖机制，早先玩家的完整键鼠序列仍缺记录。[改前证据](s7-1c-evidence/before/s7_1c_g009_test.json) · [改后证据](s7-1c-evidence/checks/s7_1c_g009_test.json)
- **永久成长。** 保留 ${legacy} 个历史天赋 ID 和实际一级能力，已买状态在新版等级里恢复。升级用项目和目标等级去重。局外购买涵盖等级与金币的单次提交，正在进行的出征继续读取原快照。扩展守卫 UI 支持初期预览和独立激活底色。伙伴专精于 G100 首通开放，G150、G250 的实际触发由隔离档验证。[天赋与专精设计](S7-1C-多级天赋与伙伴专精设计.md)
- **小院与战败。** 田地仍限四块，保留旧扩建；生产升级、有限自动收种、旧档迁移均有测试。正常战败按实际波次和击杀计价，沿用同场次去重且零贡献不支付。[小院生产](S7-1C-小院建设与生产经济报告.md) · [金币核算](S7-1C-成长经济与战败奖励核算.md)
- **验证。** 成长专项 ${growth.assertions} 条断言、${growth.failures.length} 失败，界面专项 ${ui.assertions} 条断言、${ui.failures.length} 失败。报告保留脚本交互证据和变更前后 UI 对照。源码另经独立静态 QA 检查，存档恢复、自动收获退避与共享配置发布问题已落实修整。原生画面只用隔离档、单实例串行采集。[测试明细](S7-1C-永久成长体系审阅.html#evidence)
${shopStatus ? `- **商城兼容。** ${shopStatus}` : ''}

## G099 与代表关

- G099 正常 C 档采用 ${money(normal.growth.spent)} 金币的合法成长，开场 ${normal.start_food} 粮。第一笔成熟萝卜收成在首波前，额外种下的作物在第 ${newCrop?.wave ?? '—'} 波准备期首收。首波来客峰值 ${normal.waves[0].peak_enemies}，次波开波余粮 ${normal.waves[1].food_start}。全场 ${decimal(normal.seconds)} 模拟秒、仓库 ${normal.hp}/10、漏怪 ${normal.leaks}。
- 正常 C 档的开局站位失误有单独对照。减员夹具${recoverySetup}，实际阵亡 ${Object.keys(recovery.deaths).length} 名，最终${kind(recovery.outcome)}、漏怪 ${recovery.leaks}。保留无天赋及不同成长支出的完整失败轨迹。
- 第一轮通用强化下，E 档纯长颈在 G099 及跨图对照都能获胜。叶刃打磨调整为只强化对物抗至少 30% 的目标，额外伤害在物抗计算后入账。正式关编队保持。复测 G099 E 档纯长颈${kind(g099Longneck.outcome)}、仓库 ${g099Longneck.hp}/10、漏怪 ${g099Longneck.leaks}。跨地图首轮结果仍用于后续校准。[改前数据](s7-1c-evidence/calibration-before/cross-map.json) · [改后数据](s7-1c-evidence/calibration-after/s7_1c_strategy_test.json)
- 历史 15 个疑难关首轮正常档通过 ${hard.traces.filter((row) => row.outcome === 'victory').length} 个。数值收敛后复测原失败关，仍未通过 ${hardLosses.join('、') || '无'}。全矩阵收敛后重跑达到时限时已保留完成轨迹。审阅按首轮或收敛后标注数据来源。脚本结果只代表已测策略。[正式关成长档案](S7-主线成长测试档案.json)

## 人工验收与后续

人工核对 G099 的站位、阵亡补位手感、进阶支出偏好，以及专精动作和小院托管的真实体验。Windows 多显示器、不同 DPI、真实鼠标穿透、长期生产与整机发布稳定性仍列为待验。S7-2 的新机制、护送重构、首领与 101–300 关内容等待本阶段用户确认。[人工试玩](S7-1C-人工试玩说明.md) · [S7-2 交接](S7-2-新关卡机制与BOSS系统开发交接.md)
`);

const esc = (value) => String(value ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
const table = (headers, rows, id = '') => `<div class="scroll"><table${id ? ` id="${id}"` : ''}><thead><tr>${headers.map((v) => `<th scope="col">${esc(v)}</th>`).join('')}</tr></thead><tbody>${rows.map((row) => `<tr>${row.map((v) => `<td>${esc(v)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
const names = Object.fromEntries(catalog.map((item) => [item.id, item.name]));
const tierRows = catalog.flatMap((item) => {
  let subtotal = 0;
  return item.levels.map((level, index) => {
    subtotal += level.cost;
    return [{ talents: '战斗天赋', partners: '伙伴专精', garden: '小院建设' }[item.kind], item.name, index + 1,
      money(level.cost), money(subtotal), level.gate || '初始开放', names[item.parent] || '—', level.text];
  });
});
const html = `<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>S7-1C 永久成长体系审阅</title>
<style>
:root{color-scheme:light;--ink:#24372a;--soft:#526651;--paper:#f7f3e7;--panel:#fffdf6;--line:#d6dcc9;--green:#366545}*{box-sizing:border-box}body{margin:0;background:var(--paper);color:var(--ink);font:16px/1.6 system-ui,"Microsoft YaHei",sans-serif}main,header>div{max-width:1180px;margin:auto;padding:28px clamp(16px,4vw,52px)}header{background:#e5eddb}h1{font-weight:750;font-size:clamp(27px,5vw,50px);line-height:1.14;margin:.3em 0}h2{font-size:26px;margin-top:44px}h3{font-size:19px}p{max-width:85ch}a{color:var(--green);text-underline-offset:3px}nav{display:flex;flex-wrap:wrap;gap:8px 22px}small,.sub{color:var(--soft)}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:1px;margin-top:22px;background:var(--line);border:1px solid var(--line)}.metrics>div{background:var(--panel);padding:12px 18px}.metrics b{display:block;font-size:28px}.scroll{overflow:auto;max-height:570px;border:1px solid var(--line)}table{width:100%;border-collapse:collapse;background:var(--panel);font-size:14px}td,th{padding:9px 11px;text-align:left;vertical-align:top;border-bottom:1px solid var(--line)}th{position:sticky;top:0;background:#e9efdf;white-space:nowrap}tr:nth-child(even){background:#f7f8ef}label{display:inline-grid;gap:5px;margin:0 12px 12px 0}input,select{font:inherit;color:var(--ink);background:var(--panel);border:1px solid #8b9d80;border-radius:4px;padding:6px 10px}figure{margin:0}img{width:100%;display:block;border:1px solid var(--line)}.images{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,420px),1fr));gap:16px}figcaption{font-size:14px;margin-top:4px}.number{font-variant-numeric:tabular-nums}[hidden]{display:none!important}details{margin:12px 0}summary{cursor:pointer;font-weight:700}
</style>
<header><div><p class="sub">守住萝卜田 · 正式百关 · 人工验收候选</p><h1>S7-1C 永久成长体系审阅</h1><p>单钱包连接战斗、专精和生产。以下价格来自运行时目录，关卡结果来自隔离实战轨迹。</p>
<nav><a href="#catalog">成长目录</a><a href="#economy">经济与生产</a><a href="#battle">实战记录</a><a href="#evidence">缺陷与存档</a><a href="#milestones">里程碑</a><a href="#manual">人工验收</a></nav>
<div class="metrics"><div><b>${legacy} → ${talents.length}</b>战斗天赋节点</div><div><b>${tiers}</b>天赋购买次数</div><div><b>8 × 3</b>守卫专精等级</div><div><b class="number">${money(total)}</b>全成长金币总价</div></div></div></header>
<main><section id="catalog"><h2>逐级成长目录</h2><p>基础等级沿用实际旧效果。每行列出本级增量，累计价格按同一项目的实付逐级累加。</p>
<label>成长分类<select id="family"><option value="">全部</option><option>战斗天赋</option><option>伙伴专精</option><option>小院建设</option></select></label>
<label>名称、开放关或效果<input type="search" id="query" placeholder="例如 G100 或治疗"></label><span id="matches" aria-live="polite"></span>
${table(['分类', '名称', '等级', '本级金币', '累计金币', '首通开放', '前置', '实际效果'], tierRows, 'catalog-table')}
<p>扩建沿用第 2、3、4 块田 ${econ.plots.map(money).join(' / ')} 金币，旧档已拥有田保留。</p></section>
<section id="economy"><h2>金币与生产</h2><p>基础 ${money(base)}，天赋进阶 ${money(advanced)}，专精 ${money(growth.evidence.totals.partners)}，设施 ${money(growth.evidence.totals.garden)}，开垦 ${money(plots)}。初始本金 ${money(econ.opening)}，百关首通 ${money(first)}，百关各重玩一次 ${money(replayTotal)}。</p>
${table(['行为', '可用金币', '收藏开销', '建设或全部成长支出', '相抵余额', '参考假设'], budgets.map(([name, inc, buy, build, model]) => [name, money(inc), money(buy), money(build), money(inc - buy - build), model]))}
<h3>生产投资回报</h3><p>表内按每行口径单独计算。滴灌后的基础成熟时间下限为 60 秒，储藏收益取决于实际操作频率。稳态自动产量受在线额度限制，满级四块长周期田可持续自动收获 ${money(6240)} 金币/小时。关闭游戏暂停。</p>
${table(['设施', '等级', '成本金币', '升级前金币/小时', '升级后金币/小时', '增量金币/小时', '回收小时', '估算口径'], upgrades.map(([name, rank, cost, prev, next, inc, hours, note]) => [name, rank, money(cost), decimal(prev), decimal(next), decimal(inc), decimal(hours), note]))}
<h3>战败与重玩</h3><p>G099 首通 ${first99}，重玩 ${replay}，重玩样本 ${normalPerMinute} 金币/分钟。无贡献 ${losses.zero}，首波击败三只 ${losses.early}，完成五波的高进度夹具 ${losses.late}。${loss ? `实打战败报价值 ${loss.loss_quote}，约 ${perMinute(loss.loss_quote, loss.seconds)} 金币/分钟。` : ''}退出、中断、隔离试玩及重复结算无正式补偿。技巧小游戏只作为收入补充，随机玩法收入未纳入预算。</p></section>
<section id="battle"><h2>主线实战复测</h2><p>G099 沿用 S7-1B 正式配置。C 为正常均衡档，C-guard、C-field、C-tools 使用相同预算上限。G 为越级压力档。首轮采用通用叶刃打磨，收敛后采用高物抗目标限定。结果是固定脚本与布局实际轨迹。</p>
${table(['关卡', '档案', '策略', '数值版本', '结果', '养成花费', '开局粮', '首波峰值敌', '次波开波粮', '阵亡数', '漏怪', '终局生命', '模拟秒'], data.map((row) => [row.level, row.profile, row.policy, row.revision, kind(row.outcome), money(row.growth.spent), row.start_food, row.waves[0]?.peak_enemies, row.waves[1]?.food_start, Object.keys(row.deaths).length, row.leaks, row.basket_hp.length ? row.basket_hp.join('/') : row.hp, decimal(row.seconds)]))}
<p><a href="s7-1c-evidence/calibration-before/g099.json">G099 与代表关的首轮行动、波次和失败记录</a> · <a href="s7-1c-evidence/hard/s7_1c_strategy_test.json">15 个后段关的首轮复测</a> · <a href="s7-1c-evidence/calibration-before/cross-map.json">纯长颈跨图比较</a> · <a href="s7-1c-evidence/calibration-after/s7_1c_strategy_test.json">收敛后专项</a> · <a href="s7-1c-evidence/recovery/s7_1c_strategy_test.json">首波减员夹具</a> · <a href="S7-主线成长测试档案.json">档案预算与真实购买清单</a></p></section>
<section id="evidence"><h2>结算、点亮与存档证据</h2><p>G009 改前复现「${esc(beforeBug.save_errors.join('、'))}」，金币 ${beforeBug.coins}。改后 ${bug.assertions} 条断言，${bug.failures.length} 失败，首胜 ${bug.coins} 一次到账。夹具从正式 G009 全守卫零天赋入口进入，在最后一波布置同时有多来源盾的确定性情境。</p>
<p>成长专项 ${growth.assertions} 条断言，${growth.failures.length} 失败。验证购买顺序、价格、旧档、进行中快照、失败回滚、储藏、额度、战败一次性事务及解锁提醒。</p>
${table(['回归', '断言', '失败'], checks.map((item) => [item.name, item.assertions ?? '见记录', (item.failures ?? []).length]))}
${shopStatus ? `<p>商城可见回归有 ${currentShop.failures.length} 条断言失败。${shopConclusion} <a href="s7-1c-evidence/checks/s5_shop_test.json">当前证据</a>${baselineLines.length ? ' · <a href="s7-1c-evidence/before/s5_shop_test.engine.log">原始基线日志</a>' : ''}</p>` : ''}
<p>旧树的默认底色已经存在，悬停会覆盖旧激活色，卡面也缺少等级。新界面分别渲染选中与激活，并保留悬停状态下的激活色。界面专项 ${ui.assertions} 条断言，${ui.failures.length} 失败。</p>
<div class="images">${ui.images.map((image) => `<figure><a href="s7-1c-evidence/ui/${encodeURIComponent(image)}"><img src="s7-1c-evidence/ui/${encodeURIComponent(image)}" alt="${esc(image.slice(3, -4))}" loading="lazy"></a><figcaption>${esc(image.slice(3, -4))}</figcaption></figure>`).join('')}</div></section>
<section id="milestones"><h2>公开成长里程碑</h2>${table(['内容', '正式门槛', '状态', '开放说明'], growth.evidence.milestones.map((row) => [row.name, row.gate || '—', row.planned ? '规划' : row.gate ? '随首通开放' : '初始可见', row.details]))}</section>
<section id="manual"><h2>人工验收与后续</h2><p>继续由玩家体验 G099 前两波补救窗口、八名伙伴专精强度和小院原生窗口最小化。300 关规划、目标重构与 BOSS 交接属于后续阶段。现有全部关卡的最终难度与长期收入仍待人工校准。</p><p><a href="S7-1C-人工试玩说明.md">人工试玩说明</a> · <a href="S7-主线300关整体难度与成长规划.md">300 关规划</a> · <a href="S7-2-新关卡机制与BOSS系统开发交接.md">S7-2 开发交接</a></p></section></main>
<script>
const family=document.querySelector('#family'),query=document.querySelector('#query'),matches=document.querySelector('#matches');
const rows=Array.from(document.querySelectorAll('#catalog-table tbody tr'));
function filter(){let count=0;for(const row of rows){const found=(!family.value||row.cells[0].textContent===family.value)&&row.textContent.toLowerCase().includes(query.value.trim().toLowerCase());row.hidden=!found;if(found)count++;}matches.textContent=count+' 项等级';}
family.addEventListener('change',filter);query.addEventListener('input',filter);filter();
</script></html>\n`;
write('S7-1C-永久成长体系审阅.html', html);

console.log(JSON.stringify({ legacy, talents: talents.length, tiers, total, cases: data.length, hardWins: hard.traces.filter((trace) => trace.outcome === 'victory').length,
  growth: growth.assertions, g009: bug.assertions, ui: ui.assertions, checks: checks.map((item) => [item.name, item.assertions, item.failures.length]) }, null, 2));
