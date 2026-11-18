"""Write the review table and self-contained map catalogue from actual authored data."""
import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'design/garden-guard'
ISSUES = [
    ('流程', '开波前重复确认目标、新来客', '一次开始就开波；目标和来敌放在战场常驻区。', '开波后直接进入battle，未出现确认窗'),
    ('流程', '进关前必须经过多项出征配置', '关卡缩略图直接进入布阵；词条、补给、精英放在可选高级出征。', '十章分页和直接进入关卡'),
    ('布局', '关卡增长后列表堆叠', '十章，每章十张道路缩略图；锁定条件与已通关状态可见。', '第十章显示与100项编辑列表'),
    ('流程', '每次播种都要重新选种', '左键沿用上次种子；右键换种并播种，小院也沿用上次作物。', '换种后再次播种不弹窗'),
    ('流程', '一份料理需要三次手动搅拌', '按配方一键制作，材料和成品一次结算。', '制作一次只扣一份材料，失败不生成成品'),
    ('反馈', '关闭只读菜单也提示已保存', '关闭菜单只返回游戏；修改成功时才报告具体结果。', '关闭战报不改提示文字'),
    ('反馈', '天赋失败消息被成功消息覆盖', '失败说明缺点数、前置或锁定原因，成功才更新反馈。', '零点数解锁后保留失败说明'),
    ('流程', '换工具默认挤掉第二槽，还需额外换序', '直接选Q或W槽替换；选择另槽已有工具时交换两槽。', '指定Q槽后直接替换'),
    ('反馈', '设施失败没有反应', '明确提示粮不足、非准备期、已布设或无可撤下设施。', '失败不扣粮、不改设施'),
    ('反馈', '设施已经布设但战场看不出来', '显示空落点、待触发和已使用图标；点落点进入对应路线设置。', '四路设施的渲染与保存'),
    ('反馈', '缺粮草案没有场地提示', '未招募的草案角色用半透明头像标在实际守位。', '正式绘制调用原审核头像'),
    ('反馈', '未选择伙伴点回收没有说明', '提示先选伙伴、准备期可回收。', '空选择回收显示原因'),
    ('流程', 'Claude的结界设置入口被选中逻辑挡住', '准备期右键Claude打开结界操作；选中时明确提示入口。', '结界菜单独立入口与正式模型检查'),
    ('流程', '交换守位还要一次可省略的确认', '点另一名伙伴直接交换，保留伤势、冷却和实付金额。', '原有实体保持检查继续通过'),
    ('状态', '关闭设置后仍处于隐式暂停', '菜单用遮罩状态暂停，关闭恢复打开前状态，手动暂停保留。', '运行中关闭继续走帧，手动暂停仍暂停'),
    ('状态', '同帧换弹窗留下旧控件挡点击', '旧弹窗立即移出树，再延迟释放节点。', '连续30次打开/关闭无残留遮罩'),
    ('布局', '长中文按固定字数硬换行', '按实际控件宽度自动换行，选项和悬停说明均限制宽度。', '小院和桌宠长选项、提示均在窗口内'),
    ('布局', '表单默认深灰底与棕字对比不足', '输入框、数值框、标签页、菜单统一浅底深字主题。', '编辑器早期/后期截图逐项核对'),
    ('提示', '下一波信息藏在图鉴深处', '战场常驻显示入口数量、来敌数与类型；长内容有完整悬停说明。', '预告最多两行，不压住操作区'),
    ('提示', '预告直接压在篱笆装饰上', '增加不透明底板，与地图装饰分层。', '主窗口实际渲染截图'),
    ('状态', '其他弹窗可能响应残留的奖励快捷键', '打开新弹窗时清掉旧奖励按钮引用。', '奖励与菜单回归，无重复结算'),
    ('状态', '输入名称时Q/W、空格可能触发战场', '文本编辑焦点优先处理键盘；编辑器开启时不推进战斗。', '编辑器隔离验证与输入路由'),
    ('内容', '后期仍只有两条短路的变化', '100张独立地图按两路、三路、四路推进，组合回折、汇合、交叉和双出口。', '100种几何、516波完整通关轨迹'),
    ('编辑', '修改地图可能改坏正在进行的战斗', '保存有校验和备份；进行中战斗使用快照，验证游玩不写玩家进度。', '保存重读、坏图拒绝、玩家状态精确恢复'),
    ('保存', '后台与同步保存竞争同一临时文件', '保存、读取和共享校验状态使用互斥保护，写入过程串行。', '后台与同步保存重叠后JSON完整，真实反馈回归通过'),
]
SOURCES = [
    ('Factorio · New Tooltips', 'https://www.factorio.com/blog/post/fff-318', '信息排序、删除无关参数、紧凑提示；落实为常驻摘要和可展开详情。'),
    ('Factorio · Tips and tricks', 'https://www.factorio.com/blog/post/fff-361', '提示与学习条件组织；落实为按需说明，常规操作不中断。'),
    ('Ninja Kiwi · BTD6 Map Editor', 'https://www.youtube.com/watch?v=-1M6aUdjzso', '游戏内地图创作；落实为道路、守位、波次编辑和即时校验。'),
    ('Ironhide · Kingdom Rush', 'https://play.kingdomrush.com/kingdom-rush-presskit', '塔的分工、不同环境和图鉴；落实为清晰角色信息和独立图鉴入口。'),
    ('保卫萝卜4 · 发行页面', 'https://apps.apple.com/cn/app/id1123876959', '经典塔防与场景主题参考；本项目使用自己的道路数据与审核素材。'),
    ('保卫萝卜4 · 地图打法分析（社区作者）', 'https://game.xiaomi.com/viewpoint/1374657053_1655785913443_13', '文章展示双入口、汇合点和关键位置的火力覆盖；用作道路设计参考。'),
]


def collect():
    result = []
    for path in sorted((ROOT / 'game/data/campaign100').glob('g*.json')):
        level = json.loads(path.read_text('utf8'))
        paths = level['recipe']['variants'][0]['paths']
        result.append({'id': level['id'], 'name': level['name'], 'chapter': level['chapter'], 'lanes': len(paths),
                       'turns': sum(len(p)-2 for p in paths), 'waves': len(level['waves']), 'goal': {'survive':'守仓','harvest':'收获','escort':'护送','dual':'双筐'}[level['goal']],
                       'food': level['initial_food'], 'team': level['team_cap'], 'paths': paths, 'file': path.relative_to(ROOT).as_posix()})
    return result


def main():
    levels = collect()
    data = {'date': '2026-11-17', 'issues': [dict(id=f'UX{i:02d}', category=row[0], problem=row[1], change=row[2], verification=row[3], status='已修复') for i, row in enumerate(ISSUES, 1)], 'levels': levels, 'sources': [dict(title=r[0], url=r[1], application=r[2]) for r in SOURCES]}
    (OUT / 's5_flow_review.json').write_text(json.dumps(data, ensure_ascii=False, indent=2)+'\n', 'utf8')
    rows = ''.join('<tr>'+''.join('<td>'+html.escape(str(value))+'</td>' for value in [item['id'],item['category'],item['problem'],item['change'],item['verification'],item['status']])+'</tr>' for item in data['issues'])
    maps = ''.join('<tr>'+''.join('<td>'+html.escape(str(level[key]))+'</td>' for key in ['id','chapter','lanes','turns','waves','goal','food','team','file'])+'</tr>' for level in levels)
    refs = ''.join('<li><a href="'+html.escape(url,quote=True)+'">'+html.escape(title)+'</a> — '+html.escape(application)+'</li>' for title,url,application in SOURCES)
    page = '''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>流程审查与100关交付表</title><style>
body{font:15px/1.65 system-ui,"Microsoft YaHei",sans-serif;color:#26332c;background:#fafbf8;margin:0 auto;padding:32px;max-width:1500px}h1{font-size:26px}h2{font-size:21px;margin-top:34px}p{color:#4d5a51}table{width:100%;border-collapse:collapse;background:white;margin:16px 0}th,td{text-align:left;vertical-align:top;border-bottom:1px solid #dce2d8;padding:12px}th{position:sticky;top:0;background:#eaf0e5;color:#26332c}tr:nth-child(even){background:#f6f8f3}input{padding:10px;width:min(460px,90%);font:inherit;border:1px solid #c0ccba;border-radius:4px}small{color:#667264}a{color:#29694d}.wrap{overflow:auto}
</style><h1>流程审查与100关交付表</h1><p>2026-11-17 · 本表记录本轮发现并修改的25项问题。A/B取消沿用前轮结果。合理确认保留在离开未完成战斗、放弃未保存地图等会丢失进度的位置。</p><p>100个独立JSON地图；前40关两路，41–70关三路，71–100关四路。正式模型已完成100关、516波通关轨迹，零桌边补给、零已装备天赋。自动检查不等同于人工体验认可。</p><label>查找问题或关卡 <input id="filter" placeholder="例如：播种、弹窗、G100"></label><h2>发现的问题与修改</h2><div class="wrap"><table><thead><tr><th>编号</th><th>类别</th><th>原问题</th><th>现在如何操作</th><th>验证依据</th><th>状态</th></tr></thead><tbody>'''+rows+'''</tbody></table></div><h2>100关目录</h2><div class="wrap"><table><thead><tr><th>关卡</th><th>章</th><th>路数</th><th>折点总数</th><th>波数</th><th>目标</th><th>初粮</th><th>人数</th><th>可编辑文件</th></tr></thead><tbody>'''+maps+'''</tbody></table></div><h2>查询来源与实际采用</h2><p>下列采用方式是本项目根据资料作出的设计取舍。</p><ul>'''+refs+'''</ul><small>来源：当前工程源码、隔离自动回归报告与列出的公开资料。尚未覆盖第二台实体电脑、多显示器热插拔或新玩家理解度研究。原S1–S5素材批准和已有发行包保留。</small><script>document.getElementById('filter').addEventListener('input',e=>{const q=e.target.value.toLowerCase();document.querySelectorAll('tbody tr').forEach(row=>row.hidden=!row.textContent.toLowerCase().includes(q));});</script></html>'''
    (OUT / 'S5-流程审查与100关总表.html').write_text(page, 'utf8')
    canvas = '''import { H1, H2, Text, Table, Stack, Row, useState, useHostTheme } from "cursor/canvas";
const data = '''+json.dumps(data,ensure_ascii=False)+''';
export default function Review() {
 const theme=useHostTheme(); const [tab,setTab]=useState("issues"); const [chapter,setChapter]=useState(0);
 const maps=data.levels.filter(l=>chapter===0||l.chapter===chapter);
 return <Stack gap={18} style={{padding:24,color:theme.text.primary,background:theme.bg.editor}}>
<H1>流程审查与100关交付</H1><Text>2026-11-17 · 25项已修复 · 100种道路几何 · 516波完整通关轨迹</Text>
 <Text>合理确认保留在离开未完成战斗、放弃未保存地图的位置。自动检查使用隔离存档，未人工试玩。</Text>
 <Row gap={12}>{[["issues","问题与修改"],["maps","100关目录"],["sources","查询来源"]].map(([key,label])=><button key={key} onClick={()=>setTab(key)} style={{padding:"8px 16px",border:"1px solid "+theme.stroke.primary,background:tab===key?theme.fill.secondary:theme.bg.editor,color:theme.text.primary,cursor:"pointer"}}>{label}</button>)}</Row>
 {tab==="issues"&&<><H2>审查发现与实际修改</H2><Table headers={["编号","类别","原问题","现在如何操作","验证依据","状态"]} rows={data.issues.map(i=>[i.id,i.category,i.problem,i.change,i.verification,i.status])} striped stickyHeader /></>}
 {tab==="maps"&&<><H2>前40关两路，41–70关三路，71–100关四路</H2><Row gap={8}><label>章节 <select value={chapter} onChange={e=>setChapter(Number(e.target.value))}>{Array.from({length:11},(_,i)=><option key={i} value={i}>{i===0?"全部":`第${i}章`}</option>)}</select></label><Text>{maps.length}关；每关对应独立JSON，可在游戏编辑器修改并导出。</Text></Row><Table headers={["关卡","章","入口数","折点总数","波数","目标","初粮","人数"]} rows={maps.map(l=>[l.id,l.chapter,l.lanes,l.turns,l.waves,l.goal,l.food,l.team])} striped stickyHeader /></>}
 {tab==="sources"&&<><H2>成熟游戏的处理方式与本次采用</H2><Table headers={["来源","本次采用"]} rows={data.sources.map(s=>[<a href={s.url} style={{color:theme.text.link}}>{s.title}</a>,s.application])} /><Text>以上采用方式为本项目根据公开资料作出的设计取舍。关卡使用本项目道路数据和已审核素材。</Text></>}
 <Text>来源：当前工程、隔离自动回归与所列公开资料。尚未覆盖第二台实体电脑和新玩家理解度研究。</Text>
 </Stack>;
}
'''
    canvas_path = Path('C:/Users/User/.cursor/projects/4cac2b90-7a82-4a93-bf36-8048d9777c4b/canvases/garden-guard-flow-review.canvas.tsx')
    # The managed canvas path is supplied by this workspace's project id.
    canvas_path.write_text(canvas,'utf8')
    print(json.dumps({'issues':len(ISSUES),'maps':len(levels),'canvas':str(canvas_path)},ensure_ascii=False))


if __name__ == '__main__':
    main()
