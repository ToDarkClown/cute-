"""Publish an accessible, offline handoff from measured frozen-map geography (does not produce new maps)."""
from pathlib import Path
import csv, shutil,sys
from m67_map_audit import ROOT,EVID,read,canonical
DOC=ROOT/'design/garden-guard';DEST=DOC/'m67-map-atlas'
def main():
    a=read(EVID/'map-audit.json');rows=a['rows'];DEST.mkdir(exist_ok=True)
    for name in ['all300.svg','blind34.svg','blind-key.csv']:shutil.copyfile(EVID/name,DEST/name)
    with (DEST/'levels.csv').open('w',encoding='utf-8-sig',newline='') as f:
        w=csv.writer(f);w.writerow(['G号','候选ID','区域','五关主题段','目标','规划难度','实际图形','主要来源','Q来源','道路种子','入口格','入仓步数','仓位/仓向','金币物件格','四格物件','花粮封格','高地','免费优势位','景群数','场景物件数','仓皮适配数','每波直接来敌','最近图','道路相似度','盲判候选','已通过自动战斗？'])
        for v in rows:
            src=v['source']
            label='原有引导道路' if int(v['id'][1:])<=3 else '历史Q图父版' if src.get('parent_q_slot') else '40原型/60候选道路输入' if src.get('source_core_sha256')=='994a3f90364a7d25d33b1246d8f69b89b495d40f33d88ecd383876652c85cbeb' else src.get('source','')
            w.writerow([v['id'],v['candidate'],v['region'],v['segment'],v['goal'],v['difficulty'],v['name'],label,src.get('parent_q_slot',''),v['seeds']['route'],v['entry'],v['route_steps'],str(v['home'])+'/'+v['face'],v['treasure_sizes'],v['large_treasure'],v['seals'],v['high'],v['golden'],v['landmark_groups'],v['scenery_objects'],v['shop_fits'],v['direct'],v['nearest_road']['other'],v['nearest_road']['score'],v['fun']['status'],'此表不统计，查同候选实战回执'])
    out={k:v for k,v in a.items() if k not in ('rows',)}
    (DEST/'static-summary.json').write_bytes(canonical(out))
    repro=EVID/'map-reproduction.json'
    if repro.exists():
        q=read(repro);shutil.copyfile(repro,DEST/'map-reproduction.json')
        repro_note=f"全图重新执行地图生成、最终内容及拒绝流水比对 {q['compared']} 张，整文档或拒绝反馈有差异 {len(q['failures'])} 张。逐图SHA与差异：[复产明细](m67-map-atlas/map-reproduction.json)。序列使用实际恢复记录，不能把四张旧失败关提前塞回历史搜索池。"
        focused=EVID/'map-reproduction-8-8.json'
        if focused.exists() and [z['id'] for z in q['failures']]==['G008']:
            fix=read(focused);shutil.copyfile(focused,DEST/focused.name)
            verified=(not fix['failures'] and len(fix['rows'])==1 and fix['rows'][0]['id']=='G008' and fix['rows'][0]['same_rejections'] and fix['rows'][0]['rerun_sha']==next(v['original_sha']for v in q['failures']if v['id']=='G008'))
            if verified:
                repro_note+=" 首轮299张整份一致；唯一差异G008源自最初十关沿用了历史Q父图排序，而后来的趣味筛选改变了该排序。仅恢复G008 revision 0的源排序（不固定结果，不绕过任何门槛）；[单关独立重建](m67-map-atlas/map-reproduction-8-8.json)已重现原路、原景、原目标及5条拒绝，文件SHA一致。最终覆盖300/300，其中299+1，不声称一次运行全绿；未修改冻结文件。新版本重抽每8个真实候选按全局相似度、同族权重和指定趣味轮廓优先级排序。"
    else:repro_note="本文件生成时实际全图重新生成验算仍未结束；不要把44,850对画面/道路比较误作300份逐字节复产证据。"
    b={v['id']:v for v in rows};bosslines='\n'.join(f"| {v['id']} | {v['config']['id']} | {v['length']} | {v['config']['hp']} | {'新增相遇' if v['added'] else '保留原节点'} |"for v in a['bosses'])
    report=f"""# M6/M7 · 300关道路、景群与去重验收

本报告只验**隔离版几何、资产与可操作空间**。地图结论绑定[逐关候选 ID 表](m67-map-atlas/levels.csv)，不代替同版本引擎通关、性能、原生窗口或项目方试玩。启动完整主线使用 `python -B -X utf8 tools/play_m67.py --legacy-test`；原 `python -B -X utf8 tools/play_m45.py --legacy-test` 未替换。

## 先看什么

- [300关道路总览](m67-map-atlas/all300.svg)：不启动游戏即可看入口、结尾与线路结构。绿点为入口，橙方为目标，不是游戏截图。实际B2全景、筛选和并排对比用审核台。
- [34个无标题趣味剪影](m67-map-atlas/blind34.svg)：先看编号盲猜，再对照[打乱顺序的关号和原型答案](m67-map-atlas/blind-key.csv)。24个命中原计划，另10个首选轮廓未过共用硬门但落到目录内其他有命名原型；G008是战术“双钳抱月”普通回退，不把它算成规划中的兔耳。不是“34款都一眼能认出”。G042与G049间隔7关但都是心形，建议盲看后决定是否只留一个。
- 推荐形状对照：G024猫耳、G063圣诞松树、G113钥匙、G193垂耳狗。比较策略则试 G136 订单 / G168 守仓：弯月骨架很接近，但入口后可触及的高地从22格改为84格，后者还封了22格与97格。
- [可筛选的300关CSV](m67-map-atlas/levels.csv)含候选 ID、种子、原型与来源、路长、机关、仓向、宝物、优势位、封位、逐波直接量、最近地图。详细逐关地形/景群/实际半径证据：`tmp/checks/m67-production/map-audit/map-audit.json`。离线检查命令：`python -B -X utf8 tools/m67_map_audit.py`。

## 实际编排

300个真实G号，六区各50；60个主题段，每段连续5关，不存在相邻主题段同区，六个背景、道路和BGM引用均找到。第一轮是春、夏、秋、幽林、雪、远古。每关名、G号与伙伴/机关原始身份分开管理。地块计划中正常90、放松47、战术99、挑战47、引导3、首领14；这些是设计标签，不是实测胜率。G001–003沿用新手原道路、没有未解锁的寻宝目标，两波直接敌人分别2/4、5/7、8/10。

按主要目标互斥计数：普通守仓88、多路守仓49、前哨29、反攻24、水闸20、护送26、双筐24、订单26、首领14。趣味为交叉标签。总体共{sum(len(v['direct']) for v in rows)}波。26张护送实产车辆主路32–36步，均七波四段，1/3/5/7行驶、2/4/6驻守。双筐终点间距560–672像素。前哨在对应全路43.75%–56.95%之间，两边可布阵，前方至少有一块可部署位置。水闸每图2口4线，两岸有各自的有效免费射击位；本套开局账本/基础半径测到的最高双岸共享比为G138的28.42%，不是全职业进化上限。反攻24图48窝均绑定本线真实入口，涵盖果壳16、掘地17、烤栗15窝。实战成功/失败/重试仍查QA回执。

| 首领关 | 真实身份 | 首领入仓主路/步 | 隔离HP | 来源 |
|---|---|---:|---:|---|
{bosslines}

14处里8处为原关，6处为已有身份不同成长期的再相遇，不是14种新首领。所有首领路线33–37步，必须走实际首领当波的那一路；第6波首领、第7波清尾。G150与G156保留原相隔6关的相遇，不宣称全线严格等距；相应段需看玩家对连打的感受。

## 几何/场景为什么可复核

- 实际冻结文件 {a['total']}/300 已验，{a['offline_checks']:,} 条地图/素材离线断言无失败。每对道路比较去平移、镜像及旋转后的有向边、入口目标匹配、长度和战术指标，全比较{a['pairs']:,}对。300种独立强指纹，无跨过既有硬性局部克隆门槛的组合。不是“没有相似地图”：199图的最近邻达到软提示，最接近G136/G168（0.88758）和G105/G202（0.88634）。
- 先归类来源，防止一个原型多算：3张原教学，84张以已有Q图版本作为道路父样，164张直接取40原型/60候选库后经编排与筛查，17张常规A4.1，18张独立双筐，14张双岸水闸重建；最终全局检查去重。构图、合法守位和实际波表按各G号生成。源码中的混合生产路线有时同时记录A4.1适配器名与输入库SHA；CSV按真实父版/输入签名分类，不单靠名字推断。
- 300张实景构图指纹均不同；7,350对同区布局再次比对。仅“同资产+同格位+同装饰类型”集合比较，五关主题段内最高重叠对是G133/G134（32%），其景群配方重合50%，优势位重合42.86%；G083/G085复用了同套配方，但布置集合重合28.57%、优势位12.5%。不是像素或主观审美判定。详见[对照摘要](m67-map-atlas/static-summary.json)。
- 5,737处渲染实体/地饰保持原登记尺寸，未拉伸、未旋转素材；99份场景图按登记签名实读比对。1,416组画面摆设，其中292张用了48组库中的37种、550组完整生产配方；G001–008沿用既有B2成组摆放器，无新版配方收据，不计550。冬季星树每图3–7棵。276张单仓共1,428次已登记默认/商城皮肤摆位检查，24张双筐单独验两个目标；均不以拉宽仓门掩盖路端。
- 900个名额减去3个教学关各3件空配，实际共891件：675件1×1、216件2×2。合计150张有封位、共294格；每图可操作免费位保守口径24–62（已扣需避开宝箱图标遮挡的候选格、宝箱占格及封格），且保留优势免费位。详细JSON按每张图已解锁远程守卫统计E0、E1、E2的基础/高地几何覆盖、封位值、最佳免费格。沿用V5累计范围，不把这些“可覆盖路段像素”当输出伤害、可达秒杀或实际胜率。
- 保留4,228条**进入合格路形候选后的**拒绝样本，包括2,388次等距变换重复、302次局部重复、74次带战术复核的重复、594次仓体遮脚格、413次前哨两翼不足、114次仓前短支路不足、102次寻宝不合格。原始明细 `tmp/checks/m67-production/rejections/Gxxx.json`；最早G015/G025/G035/G045因缺qid失败的原件仍保留。4,228不是所有原型进入底层几何前的尝试数。

## 真战斗可行性示例（单独证据）

[ G038从15败到四条正常粮胜法及全满仓打法](M6M7-G038战术复核与几何落子示例-20261225.md)：只改变合法布阵及后续付粮顺序，保留原冻结地图与怪潮；说明路线覆盖优先级不能由单一无差别策略取代。

## 复产与未验

{repro_note}

静态文件不是玩家认可。尤其请对照 G083/G085、G133/G134、G136/G168，以及两张心形 G042/G049，看是否“落子位置和打法确实不同”。如觉得观感重复，以单图派生候选做对照，不换背景充数，不覆盖原图及旧战绩。教学操作、玩家实测难度、实窗颗粒/遮挡和性能见本轮相应专项，不由这份离线报告宣告通过。
"""
    (DOC/'M6M7-300图道路景群与全局去重验收-20261225.md').write_text(report,encoding='utf-8')
if __name__=='__main__':main()

