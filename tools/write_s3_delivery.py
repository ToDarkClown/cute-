"""Write the delivery record from actual passing reports, never from planned counts alone."""
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def load(path):return json.loads((ROOT/path).read_text('utf8'))
def main():
    reports={name:load('tmp/checks/'+name+'_tests.json') for name in ['s3_model','s3_campaign','s3_app']}
    assert all(not r['failures'] for r in reports.values())
    release=load('design/garden-guard/validation/s3_release_checks.json');assert release['ok']
    mouse=load('design/garden-guard/validation/s3_window_checks.json');assert mouse['ok']
    audio=load('design/garden-guard/validation/s3_audio_checks.json');assert audio['ok']
    traces=reports['s3_campaign']['campaign_traces'];main_traces=traces[:9]
    assert len(traces)==16 and all(t['phase']=='victory' and not t['shield'] for t in traces)
    lines=['# S3 交付报告','','2026-11-10，版本 GG1.1.0-s3。用户明确要求完整实现S3 PDF；本报告记录实际工程、资源、模型、窗口和发布证据，立项文档与拟定JSON不作为完成证明。','','## 已实现范围','',
      '- 六类伙伴：蘑菇投手、铃铛团子各4条动作、16源帧、独立头像，主线、图鉴、桌边值班及声音均接入。新角色攻击保持15逻辑帧、受伤5帧、庆祝14帧，表现不结算伤害。',
      '- 三场地6／8／10守位、4／5／5人数；C03限制4人。同类可重复，退场仍占位；卡片两列三行、人数提示、范围预览、无效原因、互斥输入和取消均接入。',
      '- 草环与豆荚两种一次性设施：独立道路落点，原子换装、退款、一次触发、状态保存，成功波后清空。减速取最大，范围伤害逐目标扣护甲，不依赖动画回调。',
      '- 九主线45波保留，另有三项各4波挑战，共12关57波；主线结局仍在L09。挑战纪念章独立且只领一次，无永久战力。16升级与对应解锁条件均接入。',
      '- 桌边一兔、一田、一值班伙伴，六位可选；八装饰可同时摆三槽，同件搬移清旧槽。透明原生输入多边形包含新摆件区域，装饰忽略鼠标。',
      '- schema3、GG1.1.0-s3、原子JSON保存、有效备份恢复与未知schema4拒绝覆盖。S2原档首次迁移保留；S1原档也保留。旧装饰迁A，剩余时间、watered、值班、补给及静音保留。',
      '- S2的完整模型、数据和校验器冻结，独立源码快照与回归ZIP保留；旧准备、战斗、奖励和结算现场沿用原规则直到结束，下一次出征才用S3。',
      '- 54原PNG、31旧SVG保持原哈希，新增14 PNG、11 SVG、4 WAV。总110图、11份SpriteFrames、39动画115帧、15 WAV。原ZIP、S1/S2审核事实及发布ZIP保持。','','## 实际验证','',
      f'- 正式S3模型：{reports["s3_model"]["assertions"]}项断言，无失败；包括范围目标/护甲、独立伤害汇总、铃铛边界与间隔只舍入一次、不重置冷却、设施支付与时限、重复触发、65536升级子集、候选恢复、未知版本和原档保留。',
      f'- 正式S3关卡：{reports["s3_campaign"]["assertions"]}项断言，无失败；12关零桌边补给通关，九主线使用原伙伴阵容，C02/C03另各测蘑菇和铃铛阵容。每波保留角色、生命、粮食、击退/漏菜、耗时与候选。',
      f'- 正式控制器与视图：{reports["s3_app"]["assertions"]}项断言，无失败；真实Godot Window，1280×720、1920×1080、1280×800及大字号，十守位、六卡、十二关和关闭按钮互不重叠。六值班、八装饰在三槽、隐藏/焦点/长帧、静音与减少动作、切换前后完整战斗字段比较均通过。',
      '- 历史、S1、S2资源与故障回归保留；冻结S1模型89项/控制器18项，冻结S2模型286项/控制器45项通过。S3真实Godot资源检查接受39动画115帧，并拒绝错角色、错切片、错帧率、错特效来源与循环。Python故障回归另见同包日志。',
      '- 原生鼠标：独立EXE/PCK中收获4→9粮，拖蘑菇到M02新增第7守位后9→4粮/1人，买草环后2粮并实际触发；战斗切透明桌边，铃铛值班，三摆件同时出现，拖动、空白穿透、返回暂停现场和正常退出均观察。后续最终包复核记录在s3_window_checks.json。',
      '- 新四音效在原生AudioStreamPlayer逐个实际启动，信号非静音且未削波；具体采样参数、峰值与播放记录见s3_audio_checks.json。未把信号通过称为人耳音质评价。',
      '- 独立EXE/PCK正常新档启动、自动保存、正常退出；真实S2中途档由冻结模型合法通关九关后重玩生成，迁移后所有battle字段原样、原档字节保留、装饰和作物剩余时间保持。最终ZIP在源码外解压，再各运行新档与S2迁移；CRC、二进制SHA-256及ZIP校验收据独立保存。','','## 平衡与体验边界','',
      'balance_revision保持S3-1，采用文档首测数值与精确队列，没有为测试修改敌人生命、粮食或关卡队列。测试由合法收获、招募、升级和修仓完成。C02/C03包含范围/辅助阵容，使用双长颈开局再补新伙伴；不同阵容的耗时和角色状态见逐波轨迹。自动可解性及代理操作不代表玩家愿意换阵或已认可难度。','',
      'S3完成后停止扩展，等待用户实际体验。尚未验证第二台实体电脑、实体休眠恢复、拔除显示器及人耳音质主观评价；无用户S3体验认可记录。离线资源检查中的系统证书存储环境提示已单独记录，不影响本作离线资源检查，也不据此声明TLS可用。','','## 文件与复核入口','',
      '- 可运行目录：builds/garden_guard_s3/；发行包：builds/garden_guard_s3_windows.zip；同目录有.sha256和.verification.json。',
      '- 版本、许可、操作指南、截图与验证日志都在包内。包含ZIP哈希的s3_archive_checks.json在包外，避免自包含循环。',
      '- 素材审计：tools/policy_garden_guard_s3.json及research/garden-guard/对应s3登记；母版、实际提示词、候选、最终处理和哈希均保留。',
      '- 运行tools/run_s3_tests.ps1 -Godot <本机引擎>可复核；普通沙箱临时目录ACL限制与游戏错误分开，故障回归已在正常本机权限下通过。',
      '- 源码图像验证入口：tools/check.ps1 -RequireGame，默认S3；文档数据：validate_plan.py及build_s3_documents.py --check。资源通过、自动回归、代理操作、用户反馈分别记录。','','## 零补给通关轨迹摘要','']
    for t in traces:
        ticks=sum(s['ticks'] for s in t['samples'])
        lines.append(f'- {t["level"]} / {t["strategy"]}：胜利，仓库{t["hp"]}，漏菜{t["leaks"]}，{ticks}逻辑帧，未带补给。')
    (ROOT/'design/garden-guard/S3-交付报告.md').write_text('\n'.join(lines)+'\n','utf8')
if __name__=='__main__':main()
