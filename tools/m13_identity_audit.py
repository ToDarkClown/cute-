"""Candidate reference matrix and asset-closure audit, no import, engine or save access.
Run from anywhere: python -B -X utf8 tools/m13_identity_audit.py [--write]
CSV describes actual providers and inherited vs candidate coverage, not visual QA.
"""
import argparse
import csv
import hashlib
import io
import json
import re
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
GAME=ROOT/'game'
DEST=ROOT/'design/garden-guard/m13'
def obj(p):return json.loads(p.read_text(encoding='utf-8-sig'))
def paths(p):
    if not p.startswith('res://'):raise ValueError(p)
    q=(GAME/p[6:]).resolve()
    q.relative_to(GAME)
    if not q.is_file():raise FileNotFoundError(q)
    return q
def sha(q):return hashlib.sha256(q.read_bytes()).hexdigest()
def csv_bytes(rows):
    buf=io.StringIO(newline='');w=csv.writer(buf,lineterminator='\n');w.writerows(rows)
    return buf.getvalue().encode('utf-8-sig')
def inventory():
    art=obj(GAME/'data/art_library.json')
    names={r['id']:r['name'] for r in obj(GAME/'data/content.json')['guardians']}
    names['bigmouth']='菜叶柯基'; assert len(names)==8
    base='game/scripts/garden_guard/'
    e='game/tests/'
    rows=[['角色','内部ID','形态','模块','用途','原素材/正式对照','候选实际素材','调用文件/解析方法','可达性','如何替换','验证口径']]
    def row(a,form,module,use,orig,current,where,reach='候选可达',how='动态解析；源数据不改',status='源码/资源文件；非本轮原窗'):
        rows.append([names.get(a,a),a,form,module,use,orig,current,where,reach,how,status])
    t=obj(GAME/'data/s6_typing_actors.json')
    for a in names:
        b=art['actors'][a];l=art['life'][a]; paths(b);paths(l)
        c='res://tests/m12_corgi/'
        battle=c+'battle_default.png' if a=='bigmouth' else b
        life=c+'life_default.png' if a=='bigmouth' else l
        paths(battle);paths(life)
        alias={'deepseek':'s5_portrait_deepseek','claude':'s5_portrait_claude','mushroom':'s3_mushroom_portrait','bell':'s3_bell_portrait'}.get(a)
        po=art['textures'][alias] if alias else b+'#idle:0'
        portrait=c+'f1_idle_source.png' if a=='bigmouth' else po
        card=(life+'#idle:0' if a not in ('mushroom','bell') else portrait) if a!='bigmouth' else portrait
        for mod,use,old,new,where in [
            ('主线','E0战斗/攻击；原版battle_sheets仍可组成独立攻击strip',b,battle,base+'art_library.gd::battle_frames / '+e+'m12_corgi_library.gd'),
            ('招募/右键属性','E0守卫卡/本体',l,card,base+'art_library.gd::card_portrait / '+e+'m9_guard_card_data.gd'),
            ('守卫手册','基础页',po,portrait,e+'campaign_codex/catalog.gd / book.gd'),
            ('小院/桌宠陪伴','14生活状态、拥有装扮与脚点',l,life,base+'s5_cosmetic_visuals.gd / s6_pet_menu.gd / '+e+'m12_corgi_library.gd'),
            ('装扮商城','预览/换装；使用库存已有稳定actor id',l,life,base+'s5_shop_view.gd::refresh / s5_cosmetic_visuals.gd'),
            ('小院管理中心','伙伴卡/口味/照片',po,portrait,base+'s6_manage_pages.gd / s5_menus.gd::companion_photo')]:
            row(a,'E0',mod,use,old,new,where)
        if a=='bigmouth':
            for skin in ('default','bigmouth_garden'):
                for context in ('battle','life'):
                    asset=c+context+'_'+skin+'.png';paths(asset)
                    row(a,'E0','商城/生活/战斗','已有皮肤 '+skin+' / '+context,'s5_cosmetic_art.json/frames/'+a+'/'+skin+'/'+context,asset,e+'m12_corgi_library.gd::frame_set; '+base+'s5_cosmetic_visuals.gd')
        if a in t:
            row(a,'E0','打字桌宠','已有真实键盘动作；不移植战斗图','res://data/s6_typing_actors.json',t[a].get('pose', 'res://data/s6_typing_actors.json#'+a),base+'s6_typing_actors.gd::available / s6_pet_menu.gd::typing_companions')
        else:row(a,'E0','打字桌宠','无该角色打字骨架','无','无',base+'s6_typing_actors.gd::selectable','不可达（由白名单确定）','保留原名单')
    manifests={n:obj(GAME/f'tests/{n}/manifest.json')['forms'] for n in ('m8_forms','m12_forms','m12_forms_v2')}
    canonical=manifests['m8_forms']; assert len(canonical)==32 and len(manifests['m12_forms_v2'])==12
    checksum={}
    for k in sorted(canonical):
        a=canonical[k]['actor']
        owner=('m12_forms_v2' if a in ('bigmouth','mushroom','fog') else 'm12_forms' if a=='bell' else 'm8_forms')
        r=manifests[owner][k]
        assert r['actor']==a and r['tier'] in (1,2) and all(x in r['clips'] for x in ('idle','attack','death'))
        for pose,spec in r['clips'].items():
            q=paths(spec['path']);actual=sha(q)
            assert actual==spec['sha256'] and spec['frames']>0,(k,pose)
            checksum[spec['path']]=actual
        poster=r.get('portrait_texture',r['clips']['idle']['path'])
        if 'portrait_texture_sha256' in r: assert sha(paths(poster))==r['portrait_texture_sha256']
        for mod,use,where,target in [
            ('战斗','动作→真实clip；不承诺低阶历史美术含独立受击或起身',e+'m8_form_view.gd::actual_spec / m12_form_view.gd::clips',r['clips']['idle']['path']+'; '+','.join(r['clips'])),
            ('进化选择/右键/过场','对应路线阶数预览；E1、E2不混用',e+'rework_ui_menu.gd / m9_guard_card_data.gd / m9_evolution_fx.gd',poster),
            ('图鉴/成长画册','路线页高清立绘或认可的待机帧',e+'campaign_codex/book.gd / m12_forms_gallery.gd',poster)]:
            row(a,k,mod,use,canonical[k]['clips']['idle']['path'],target,where,how='manifest: '+owner,status='全部列举clip逐一校验PNG哈希；非原窗')
    for module,code,why in [
        ('怪物/机制图鉴',e+'campaign_codex/catalog.gd / m12_theme.gd','真实关卡与目标解释，不配新的角色形象'),
        ('战役选关/成长/结算',base+'s7_campaign_expectations.gd / s7_campaign_result.gd','实际成长项/胜败文案；若未呈现角色图不造图'),
        ('首教/帮助',e+'m9_guide.gd / m11_copy.gd / m12_theme.gd','含历史旧角色名的旧定义保留；候选使用当前提示'),
        ('天赋',e+'m8_talent_tree.gd / m11_talent_tree.gd','沿用现有天赋名和实际收益'),
        ('主动技能',e+'m11_skill_rules.gd / m11_copy.gd','原技能图标；不将道具强行做成进化角色')]:
        row('显示规则','—',module,why,'正式旧表','M12派生/候选投影',code)
    row('bigmouth','E0','正式旧模式','历史外观有意保留',art['actors']['bigmouth'],art['actors']['bigmouth'],base+'art_library.gd','正式旧入口可达','不替换')
    row('bigmouth','E1/E2','M12 V1对照','历史进化对照','res://tests/m12_forms/manifest.json','res://tests/m12_forms/manifest.json',e+'m12_form_view.gd::_ensure','仅显式 --m12-art-v1','保留原件')
    for original in ['evolution-v2/originals/corgi.png','evolution-v2/originals/mushroom.png','fog-variants/originals/spirit.png']:
        row('美术定稿','原画','设计源稿',original,'design/garden-guard/m12/'+original,'上述manifest派生',e+'m12_form_view.gd','工作树档案，不是运行装载路径','保留原画/历史原件')
    # Expand actual SKU targets rather than saying all companions own every product.
    store=obj(GAME/'data/s5_cosmetic_art.json')
    for f in ('s5_shop_catalog','s5_shop_expansion','s5_shop_disguises'):
        data=obj(GAME/f'data/{f}.json')
        for it in data['items']:
            dest=it['id']; category=it['slot']
            for actor in it['targets']:
                if actor not in names: continue
                visual=data.get('visuals',store.get('items',{})).get(dest,{})
                if category=='skin':
                    key=f'{actor}/{dest}/life'
                    old=data.get('frames',store['frames']).get(key, 'renderer:'+actor)
                    target='res://tests/m12_corgi/life_bigmouth_garden.png' if actor=='bigmouth' and dest=='bigmouth_garden' else old
                else:
                    old=visual.get('texture',visual.get('runtime_texture','data/'+f+'.json#'+dest));target=old
                if isinstance(target,str) and target.startswith('res://'): paths(target)
                row(actor,'E0','商城SKU','/'.join((dest,category,it['name'])),old,target,base+'s5_cosmetic_visuals.gd::apply / s5_cosmetics.gd; game/data/'+f+'.json',
                    how='原SKU与适用目标、解锁/款式不变；柯基头位/调色经F1实例映射',status='按真实catalog目标和贴图核查；非每SKU实窗')
    for alias in ('s4_photo_bigmouth','s4_hanging_bigmouth','s4_theme_bigmouth'):
        current='res://tests/m12_corgi/f1_album.png' if 'photo' in alias else art['textures'][alias]
        paths(current)
        row('bigmouth','E0','相册/心愿摆设',alias,art['textures'][alias],current,e+'m12_corgi_library.gd::texture / game/data/s4_rules.json',
            how='照片替换；萝卜挂件/空岛本就不是旧角色，不误删')
    with (DEST/'arcade-reference-matrix.csv').open(encoding='utf-8-sig',newline='') as fh:
        arc=list(csv.reader(fh));assert len(arc)>1
        for entry in arc[1:]:
            assert len(entry)==11
            rows.append(entry[:2]+['各模块既有形态']+entry[2:9]+[entry[9]+"；"+entry[10]])
    return rows,checksum
def copy_rows():
    historical=(ROOT/'design/garden-guard/m11/M11-新版图鉴接入与文案62项处理.md').read_text(encoding='utf-8-sig')
    source=(ROOT/'design/garden-guard/campaign-copy-audit/01-可执行修改清单.md').read_text(encoding='utf-8-sig')
    hist={}
    for l in historical.splitlines():
        if re.match(r'^\|[A-E]\d\d\|',l):
            id,sev,entry,old=l.strip('|').split('|',3);assert id not in hist;hist[id]=(sev,entry,old)
    ids=[prefix+str(i).zfill(2) for prefix,n in zip('ABCDE',(36,8,5,4,9)) for i in range(1,n+1)]
    assert all(i in hist and i in source for i in ids) and len(hist)==62
    current={
      'A01':'M12 objective/heading读真实escort/inlet数组；不固定总波数','A02':'M12 真实波数与drive；查m12_theme_index并用冻结波表对照','A03':'G057驻守/下一行车走m11_copy.escort_lines','A04':'M12按实际boss_wave/cleanup_wave及低雾；不把所有首领当同一招','A05':'收获/交货目标读本关配置；不改经济','A06':'前哨存活并通关额外1000模拟金币；拆窝不会撤销另一队','A07':'24双筐按真实方向；闸门自动切换','A08':'图鉴猫火垄/余烬分开，基础5粮','A09':'推荐部署猫教火萝卜，不教纸盾','A10':'雾团飞雨/薄雾分开','A11':'急救自救与真实队列，不固定关号','A12':'帮助3选1免费方向，每实例4+4粮','A13':'胜败成长提示从模型解析名字/专精，失败不提示移动','A14':'候选底栏不能移位/互换；左脚格看射程','A15':'M11 lesson自选空草地','A16':'猫招募说明实际分支','A17':'守望铃说明与触发收益需分开（本轮不平衡）','A18':'留叶不以是否收费代替实际救援','A19':'菌毯标记不代替有效伤害','A20':'长颈合法反复打断，不能称每波仅一次','A21':'MainHelpButton实际打开手册；本轮未穷举大字','A22':'进化/超级进化，费用各4，不交叉累计','A23':'属性卡实际净增/范围，非UI拟数','A24':'收菜/浇水按真实剩波，水壶提前一波','A25':'首领自动预警和复看不设常驻确认','A26':'优先真实右键属性','A27':'追雨不可误写追所有首领','A28':'根据信息类别区分额外伤害、击退和队友护盾','A29':'放弃/稍后选择不等于消耗','A30':'单格/四格都叫宝物，不统一称为箱子','A31':'实际tool_effect在候选明确“放一个临时射手”；修复选关开放预告另读旧hint的支路。次数无限仍需条件与真实付粮','A32':'倒地处花粮替补，无满额限制','A33':'猫普通强化与回顾均为火萝卜；保留正式旧版','A34':'薄雾减速不强加到雨带','A35':'球印向前滚动','A36':'锁定守卫悬停取实际提示','B04':'新增源头修复：成长里程碑/战败专精沿用新天赋语义','B05':'无独立守位人数上限，原版仍有自己的规则','B08':'实际入口与逻辑路线区分'}
    out=[['编号','历史级别','原审查入口','M11历次状态（历史，不冒充本轮实测）','M13复核结果/跨时代保留','证据等级']]
    for id in ids:
        sev,entry,old=hist[id]
        out.append([id,sev,entry,old,current.get(id,'保留明列的历史/正式迁移边界；不因M13候选替换正式材料' if id[0] in 'BC' else '历史验证义务保留，不从静态报告推断本轮通过'), '历史记录＋当前数据/源码对照；非62项逐项原生操作'])
    return out

def verify_copy_sources():
    # Check actual data binding and sources; deliberately no claim of simulated battle/UI from this.
    theme=obj(GAME/'tests/m12_theme_index.json')
    maps=theme['levels']; assert set(maps)=={f'G{i:03d}' for i in range(1,301)}
    assert len({v['name'] for v in maps.values()})==300
    assert all(r['id']==gid and r['candidate_id'] for gid,r in maps.items())
    assert sum(len(v['wave_names']) for v in maps.values())==2652
    scripts={
        'model_aim_decoy':('scripts/garden_guard/s5_model.gd',['uses_grain_skills() and id=="radish_decoy"','放一个临时射手']),
        'preview_decoy':('scripts/garden_guard/s7_growth.gd',['model.tool_effect(id) if candidate and id=="radish_decoy"']),
        'cat_talent':('scripts/garden_guard/m13_identity.gd',['绵延火垄','雨势延留','同路火区总长','"spec_claude"']),
        'cat_fog':('tests/m11_copy.gd',['火萝卜','离火','雨云有目标就能飞往路面降雨']),
        'tool_count':('tests/m11_skill_rules.gd',['不限次数','首次成功施放']),
        'new_maps':('tests/m12_theme.gd',['row.special.boss_wave','row.special.cleanup_wave','s.drive','dual_names(gid)']),
        'evolution':('tests/m11_copy.gd',['每只可花4粮进化，再花4粮超级进化','守卫进化']),
    }
    for key,(p,words) in scripts.items():
        actual=(GAME/p).read_text(encoding='utf-8-sig')
        for token in words: assert token in actual,(key,token)
    return {'unique_names':300,'actual_wave_titles':2652,'bindings':list(scripts)}

def main():
    p=argparse.ArgumentParser();p.add_argument('--write',action='store_true');args=p.parse_args()
    rows,checks=inventory();texts=copy_rows()
    result={'scope':'offline registry and clip SHA; not runtime or independent QA','actors':8,'states':40,'route_states':32,'resource_matrix_data_rows':len(rows)-1,'checked_unique_motion_pngs':len(checks),'copy_items':len(texts)-1,'current_copy_sources':verify_copy_sources(),'clip_hashes':checks}
    files={
        DEST/'M13-角色与资源实际引用矩阵.csv':csv_bytes(rows),
        DEST/'M13-62项文案逐项复核.csv':csv_bytes(texts),
        DEST/'evidence/m13-identity-inventory.json':(json.dumps(result,indent=2,ensure_ascii=False,sort_keys=True)+'\n').encode()}
    for f,data in files.items():
        if args.write:f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(data)
        elif not f.is_file() or f.read_bytes()!=data:raise SystemExit('evidence differs: '+str(f))
    print({k:v for k,v in result.items() if k!='clip_hashes'})
if __name__=='__main__':main()
