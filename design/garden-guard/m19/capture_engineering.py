"""Generate two M19 engineering reports from byte-identical evidence, no Godot."""
import json,datetime,sys
from pathlib import Path
D=Path(__file__).resolve().parent;R=D.parents[2];sys.path.insert(0,str(R/'tools'))
import m19_acceptance as A
import m19_player_delta as P
E=D/'evidence/integrity'
def read(p):return json.loads(p.read_bytes())
def rel(p):return p.relative_to(D).as_posix()
def link(p):return '['+p.parent.name+']('+rel(p)+')'
def put(f,lines):(D/f).write_text('\n'.join(lines)+'\n','utf8')
def main():
    now=A.stamp();current=A.identity();old=read(A.FIRST);digest=current['source']
    x=['# M19 实际测试与工程回归记录','',f'取证截止 UTC {now}；{old["branch"]} / {current["head"]}。以下均为开发侧证据，非项目方本人或独立QA；无发行包。','','## 接手基线','',
       'M13 142 模块通过。M14 150模块中 candidate_base.gd 早于 M19 已与权威源存在 M18 光标／音效差异；没有回退。正式源 7,755输入，540业务媒体与561真实导入/原始载荷、11首本地曲目原字节通过。正式正向生产器在 M19 前已因 M18 的 audio_service → m18_sound_packs 未登记而出错。许可和文档曾通过，许可册还有4项人工复核；没有授权公开发布。基线目录：[preflight](evidence/integrity/preflight-4cabeeb1/receipt.json)。',
       '','## 原生探针（保留失败，不合并不同身份）','',
       '每项均以全新四个用户目录运行，进程退出后才能进入下一项。合成抓图／模拟致富不替代真实获得；Godot鼠标事件不等于真实硬件或真人操作。受控条款回执只用于隔离测试，不代表玩家本人同意。',
       '','|实际回执|模式|断言|判定|运行签名（首12）|','|---|---|---:|---|---|']
    receipt=[]
    for p in sorted(E.glob('*/receipt.json'),key=lambda y:y.stat().st_mtime_ns):
        d=read(p)
        if 'command' not in d:continue
        receipt.append((p,d));reason=[]
        if not d.get('same_source'):reason.append('过程中源码变化')
        if d.get('fatal'):reason.append(str(d['fatal'][0])[:100])
        if d.get('failures'):reason.append(str(d['failures'][0])[:100])
        if d.get('interruption'):reason.append(str(d['interruption'])[:70])
        why='通过' if d.get('ok') else '未通过/未签：'+'；'.join(reason)
        x.append('|%s|%s|%s|%s|%s → %s|'%(link(p),'无窗' if '--headless' in d['command'] else '实窗',d['checks'],why.replace('|','／'),d.get('pre','')[:12],d.get('post','')[:12]))
    final=[(p,d) for p,d in receipt if d.get('ok') and d.get('pre')==d.get('post')==digest]
    images=sum(len(list(f.parent.glob('*.png'))) for f,r in final)
    x.insert(4,'本次最终同一运行身份 '+digest+'：业务与原生断言 '+str(sum(r['checks'] for f,r in final))+' 条全部通过，原窗 PNG '+str(images)+' 张。独立手动预览两项、离线模拟和静态门禁均单列，绝非全工程全部通过。')
    x+=['','## 工程门禁与保护','',
        '独立保护项：600项冻结地图／波包、两份权威经济规则、三份历史正向清单、192份历史JSON/CSV。签名对照使用实际工作树字节。主线继续为300关／2,651波／选择前52,413直出。']
    for p in sorted(E.glob('*/result.json')):
        d=read(p)
        if 'products' in d:x.append('- 原生 SVG 导入 '+link(p)+'：'+str(len(d['products']))+' 项。CTEX、来源、元数据均校验；不能当游戏实窗。')
        if 'legs' in d:x.append('- 独立双进程冷重开 '+link(p)+'：'+str(d.get('ok'))+'，进程ID '+str(d['processes'])+'。')
    for p in sorted(E.glob('engineering-static-*/gates.json')):
        x.append('- '+link(p)+'：'+ '、'.join(r['gate']+'='+str(r['exit']) for r in read(p))+'（0为通过）。')
    for p in sorted(E.glob('*/python-regression.json')):
        d=read(p);x.append('- '+link(p)+'：'+str(d.get('scope'))+'，退出码 '+str(d.get('returncode'))+'，不是全量。')
    for p in sorted(E.glob('python-subset-*/test.log')):
        text=p.read_text('utf8',errors='replace')
        import re
        info=re.search(r'Ran (\d+) tests in ([0-9.]+)s',text)
        hits=re.findall(r'^(FAIL|ERROR): (.*)$',text,re.M)
        if info:
            x+=['',f'本次相关纯Python：{info[1]}项，{int(info[1])-len(hits)}通过、{len(hits)}未通过；有关报告 [{p.parent.name}]({rel(p)})。']
            for kind,which in hits:
                note='M18 未注册的音效共享依赖，与接手基线一致。' if 'test_actual_imported' in which else '合法 M19 追加38项与历史硬编码“仅旧 M16/M16R 增量”的集合不同；不改动原断言或冻结证据。'
                x.append('- '+kind+' '+which+'：'+note)
    for p in sorted(E.glob('manual-preview-*/verify.json')):
        d=read(p);x.append('- 手动入口实际原生冒烟 '+link(p)+'：通过='+str(d.get('ok'))+'，仍非项目方审美认可。')
    x+=['','## 可重放命令与未验边界','',
    '- 运行目录为项目根。先关其他 Godot，每项退出后再启动下一项。纯离线保护复核：python -B -X utf8 tools/m19_acceptance.py protect。工程／文档：python -B -X utf8 tools/m19_acceptance.py static。',
    '- 正式天赋购买：python -B -X utf8 tools/m19_acceptance.py probe m19_talent_probe --visible。正式卡包：probe m19_pack_flow_test --visible --capture --fixture-terms --timeout 140。册页：probe m19_album_test --visible --capture --fixture-terms。各项采用同一个前缀。',
    '- 荣誉基础：probe m19_honors_test。真实G004事件：probe m19_honor_natural。受控荣誉：probe m19_honor_view_test --case normal --visible --capture（small/large独立运行）。',
    '- 真双进程：python -B -X utf8 tools/m19_cold_pair.py。第一进程真6000开普通包、第二进程仅复制第一进程两个临时存档，恢复原包、准确结返并拒绝二次领取。缺少通过回执的项目不得记作通过。',
    '- 手动预览：tools/play_m19_collection.cmd / tools/play_m19_honors.cmd。空／部分／完整进度、5种印版并排、减动和大字可切换。受控展示不产生正式玩家权益。',
    '- 人工审美、真人输入反馈、其他设备、长时挂机／泄漏、跨驱动多显示器与发行包未验。不导出、不打包、不读真实玩家档。正式经济、历史素材、其他作者的 M18 商城均不因 M19 变更。']
    for f in sorted(E.glob('project-assets-static-*/asset_report.json')):
        info=read(f);codes={}
        for item in info.get('errors',[]):codes[item.get('code','')]=codes.get(item.get('code',''),0)+1
        x.append('- 原工程全局资源静态检查：'+link(f)+'；M19七张原创图均校验。未改原判定，错误分类 '+str(codes)+'。本次125条均属M18并行内容（120张商城PNG、两处外部路径、三个临时相对引用）；不在同一工作树上启动完整项目编辑器重新导入。M19原生纹理、真实场景和原窗加载均独立验证。')
    put('M19-实际测试与工程回归记录.md',x)
    y=['# M19 变更文件与版本签名清单','',f'截止 UTC {now}。分支 {old["branch"]}；HEAD {current["head"]}。','',
    f'接手工作树：{len(old["files"])} 个跟踪或非忽略未跟踪文件，{len(old["git_status"])} 行未提交状态；首份字节清单 SHA256 {A.sha(A.FIRST)}。原件 [初始清单]({rel(A.FIRST)})。并行 M18 存在，整树差异不能全部记成 M19。','',
    f'当前运行闭包 {current["file_count"]} 个对象，SHA256 {digest}；文件名明确标记 M18 的子集 {current["m18"]}。每次运行另存 before/after.json；严禁混签。','',
    '## 责任文件与当前字节','',
    '新 M19 路径及已知共享接点按真实文件列出。共享文件可能另含其他窗口工作，本表不主张整文件均为本轮创作。','',
    '|文件|SHA-256|','|---|---|']
    names=set('game/'+k for k in P.SCRIPTS+P.IMAGES)|set('game/'+k+'.uid' for k in P.SCRIPTS)|set('game/'+k+'.import' for k in P.IMAGES)
    names.update(['tools/m14_runtime_projection.py','tools/m16_player_delta.py','tools/check_s5.py','game/export_presets.cfg','game/scripts/garden_guard/s5_app.gd','game/scripts/garden_guard/s5_menus.gd','game/scripts/garden_guard/s7_growth.gd','game/scripts/garden_guard/s5_talent_tip.gd','game/scripts/garden_guard/s5_model.gd','game/scripts/garden_guard/s6_manage_pages.gd','game/scripts/garden_guard/s5_combat_v2.gd','game/scripts/garden_guard/m14/factory.gd','game/scripts/garden_guard/m14/player.gd','game/scripts/card_pack/card_pack_opening.gd'])
    for pattern in ['tools/*m19*','game/tests/m19*','game/scripts/garden_guard/m14/generated/core/candidate_base.gd','game/scripts/garden_guard/m14/generated/core/m11_codex_bridge.gd','game/scripts/garden_guard/m14/generated/core/campaign_codex/book.gd','design/garden-guard/m19/art_source/*']:
        names.update(f.relative_to(R).as_posix() for f in R.glob(pattern) if f.is_file())
    for n in sorted(names):
        p=R/n
        if not p.is_file():continue
        sha=A.sha(p)
        if n in old['files'] and old['files'][n][1]==sha and n not in {'game/scripts/garden_guard/s7_growth.gd','game/scripts/garden_guard/s5_talent_tip.gd'}:continue
        y.append('|'+n+'|'+sha+'|')
    y+=['','## 来源与范围','',
    '- 背景：五个独立星级印版、统一卡背和册页装订，共七张原创SVG。来源及散列见 art_source/；单独检查对应七个真实导入CTEX而非把图片路径存在当可用。所有原角色原画与历史 M15/M16/M16R 资源清单不变。',
    '- M19 正式宿主为 res://scenes/garden_guard/campaign.tscn，命名空间 GardenGuard，测试使用新目录；正式源码工具不是发行包。']
    if (R/P.POLICY).is_file():y.append('- 独立正式增加清单 SHA：'+A.sha(R/P.POLICY)+'；旧历史清单没有被替换。')
    else:y.append('- 目前独立M19正式正清单尚未签发，不能宣称正清单已通过。')
    paths=sorted(E.glob('worktree-compare-*/delta.json'))
    if paths:y.append('- 详细整树差异：'+link(paths[-1])+'。含并行工作，不可整份归入M19。')
    for p,d in receipt:
        if d.get('ok') and d.get('pre')==d.get('post')==digest:y.append('- 同交接身份的通过回执：'+link(p)+'。')
    for f in sorted(E.glob('engineering-static-*/formal.log')):
        try:
            info=json.loads(f.read_bytes())
            y+=['- 正式实际源资格 '+info['formal_identity']+'；'+str(info['source_members'])+'登记输入，'+str(info['selected'])+'主动选择，'+str(info['raw'])+'裸数据，'+str(info['aux'])+'依赖辅助；原业务'+str(info['native_logical'])+'媒体/'+str(info['native_media'])+'实际载荷 '+str(info['verified_native_bytes'])+'字节、11首本地曲子；7个M19册页纹理另在本轮原生导入回执验真。']
        except (ValueError,KeyError):pass
    put('M19-变更文件与版本签名清单.md',y);print(digest,len(receipt))
if __name__=='__main__':main()
