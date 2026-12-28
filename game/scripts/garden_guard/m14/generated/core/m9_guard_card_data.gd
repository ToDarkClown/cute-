extends RefCounted

## All numbers are queried from this placed guardian; no global actor or selected
## card is mutated to quote the next tier. Excludes unchanged/literal +0 gains.
const Forms=preload("res://scripts/garden_guard/m14/generated/core/m8_form_view.gd")
const BASE := {
	"bigmouth":"截住迎面来的怪，在路口咬住它。","healer":"把治疗送给圈内最缺血的伙伴。",
	"fog":"薄雾拖慢身边的来客；雨云追到路面落雨。","bell":"给圈内伙伴打拍子，让他们更快出手。",
	"deepseek":"篮球把同路的来客推回去。","claude":"抛出火萝卜；留在火路上的怪还会被灼烧。",
	"longneck":"盯住最接近终点的怪；第四发打得更重。","mushroom":"一枚小炸弹落地，波及目标周围的怪。"
}
const ROLE := {"bigmouth":"拦截","healer":"治疗","fog":"控场","bell":"辅助","deepseek":"击退","claude":"灼烧","longneck":"点杀","mushroom":"爆破"}

static func portrait(app,g:Dictionary,rid:String,stage:int)->Texture2D:
	if stage<=0:return app.art.portrait(g.actor)
	var key:="%s:%d"%[rid,stage]
	if app.model.has_method("m12_active") and app.model.m12_active() and load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").is_v2_key(key):
		return load("res://scripts/garden_guard/m14/generated/core/m12_form_view.gd").approved_portrait(key)
	var frames:=Forms.actual_clips(app.model,key)
	if frames!=null:return frames.get_frame_texture(&"idle",0)
	# Never show the base body as though it were the purchased form.
	return null

static func gains(m,g:Dictionary,tier:int)->String:
	if tier>=2 or m.route_for(g.id).is_empty():return ""
	var a:Dictionary=m.guardian_stats(g)
	var b:Dictionary=m.v5_stage_stats(g,tier+1)
	var row:=PackedStringArray()
	var output: String="heal" if g.actor=="healer" else "damage"
	if g.actor!="bell" and int(a.get(output,0))!=int(b.get(output,0)):
		row.append("%s %d → %d"%["治疗" if output=="heal" else ("火伤" if g.actor=="claude" else "攻击"),int(a[output]),int(b[output])])
	if not is_equal_approx(float(a.radius),float(b.radius)):row.append("范围 %d → %d"%[roundi(a.radius),roundi(b.radius)])
	if int(a.hp)!=int(b.hp):row.append("体力上限 %d → %d"%[a.hp,b.hp])
	return ("    ".join(row)).replace("体力上限","生命上限") if m.has_method("m11_active") and m.m11_active() else "    ".join(row)

static func values(m,g:Dictionary,rid:String)->Array:
	var d:Dictionary=m.guardian_stats(g)
	var ticks:int=m.effective_interval(g)
	var cadence:="间隔"
	var caption:="攻击"
	var value:=str(d.get("damage",0))
	var explanation:="每次普通攻击的基础伤害；实际扣血还取决于抗性。"
	match g.actor:
		"healer":caption="治疗";value=str(d.heal);explanation="单次基础治疗量；只对受伤的队友生效。"
		"claude":caption="火伤";explanation="单枚火萝卜的主目标伤害预算，分作直击和两跳地火，并非每跳都打出这个数字。"
		"fog":caption="薄雾减速";value="%d%%"%roundi(float(d.slow)*100.);explanation="基础薄雾的减速率；雨云的减速单独结算，只取更强的一种。"
		"bell":
			var shield:bool=m.combat.guardian_form(g)=="bell_calm"
			caption="群体辅助";value="护盾" if shield else "加速"
			explanation="为圈内伙伴撑起护盾。" if shield else ("只给双人组打拍子。" if rid=="bell_duet" else "让圈内伙伴更快出手。")
			cadence="铃声间隔"
			# M8Support.bells: independent pulse, not the nonexistent basic attack.
			ticks=roundi((80 if shield else 60)*m.Balance.attack_slow(m,g,m.state.battle.tick))
	var m11:bool=m.has_method("m11_active") and m.m11_active()
	if m11 and g.actor=="claude":explanation="单枚火萝卜的伤害分为直击和两次地火。离开火路可能少受灼烧；余烬路线另有离火效果。"
	return [["生命","%d/%d"%[g.hp,d.hp],"当前 / 上限"+("；另有 %d 点护盾"%g.shield if g.get("shield",0)>0 else "")],
		[caption,value,explanation],
		["范围",str(roundi(d.radius)),"当前站位的作用范围，含地形与进化加成；左键脚下查看。" if m11 else "此脚格上的实际半径，含适用的地形与进化加成；左键脚格看范围。"],
		[cadence,("%.2f"%float(ticks*m.STEP)).trim_suffix("0").trim_suffix(".")+"秒","当前出手间隔，受加速和减速影响。" if m11 else "按当前实例状态计算的出手间隔；加速、减速会改变它。"]]

static func skill(m,g:Dictionary,r:Dictionary,tier:int)->String:
	if not r.is_empty():return str(r[["base","up","up2"][tier]])
	if g.actor=="bell" and m.combat.guardian_form(g)=="bell_calm":return "定时给圈内伙伴撑起护盾。"
	return str(BASE.get(g.actor,""))
