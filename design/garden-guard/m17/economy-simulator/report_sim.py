"""Generate M17 player growth report from the stored simulation, without access to saves or Godot."""
from run import A,BASE,DATA,load
sim=load(DATA/'simulation.json'); co={(r['plan'],r['persona']):r for r in sim['cohorts']}; by={(r['plan'],r['persona'],r['node'],r['q']):r for r in sim['rows']}; long=load(DATA/'simulation-longterm.json'); ext={(r['plan'],r['persona']):r for r in long['cohorts']}; pids='ABCDEFG'
def f(n):
 if n is None:return '—'
 if isinstance(n,str):return n
 return f'{n:,.0f}' if abs(n)>=1000 or n==int(n) else (f'{n:.2f}' if abs(n)<1 else f'{n:.1f}')
def r(p,n,plan='0',q='p50'):return by[plan,p,n,q]
def trip(d):return ' / '.join(f(d[k]) for k in ('p10','p50','p90'))
def table(cols,rows):return '\n'.join(['| '+' | '.join(cols)+' |','| '+' | '.join(['---']*len(cols))+' |']+['| '+' | '.join(map(str,row))+' |' for row in rows])
l=[];w=l.append
w('# M17｜玩家成长模拟与长期目标分析')
w('**结论：新档不是买不起第一件装扮，而是不一定想花战斗成长的钱。** 6000 开局金，选 4200 的柯基耳扣再做 1500 的扎根教学还剩 300。混合型模型首次实际买外观在当前版约15分钟，优惠版仍约14分钟。相比继续增加早期金币，应优先把能佩戴的心愿商品、购买后的实际样子和仍能支付的关键天赋并排给玩家看。')
w('**真正拉长的是后段选择。** 在同一行为预算下，全122战斗阶毕业，中位主线玩家约143主动小时，混合约302小时。针对后段降价后分别约103、241小时；地图数、怪潮和初始余额都不用改。以下为假设驱动的离线模拟，不是玩家胜率、实窗或留存数据。')
w('## 口径与复现')
w('0为 M16 冻结清单，M18另列。上游逐关冻结数据、天赋实际前置、合法SKU、9款小游戏、兼容小院时钟分别来自 data/campaign.json、growth.json、modes.json。一次性最大主线1,957,141（不含开局），不能当正常玩家固定收入。')
w('从本目录依次运行：python -B -X utf8 economy-simulator/run.py；python -B -X utf8 economy-simulator/long_horizon.py；python -B -X utf8 economy-simulator/check_simulation.py；python -B -X utf8 economy-simulator/report_sim.py。模拟支持 --seed / --replicates / --plans / --personas / --assumptions 自建副本 / --out simulation-custom。7类×4方案×48固定种子、1,344条轨迹；25个节点×3分位=2,100行；另有168条长窗。逐项见 data/simulation.csv / .json、simulation-longterm.json。分位属各字段边际分布，中位数组不可恰好相加。')
w('## 透明的行为假设')
w(table(['类型','每日主动/另计后台min','主线/机台/小院/其他 %','预算：战斗/商品/其他 %','失败/重玩/拾箱 %','速度'],[[p+' '+a['name'],str(a['day_minutes'])+'/'+str(a['background_minutes']),'/'.join(str(round(a[k+'_share']*100)) for k in ('campaign','arcade','yard','other')),'/'.join(str(round(a[k+'_budget']*100)) for k in ('talent','skin','other')),'/'.join(str(round(a[k]*100)) for k in ('failure_probability','replay_probability','treasure_probability')),a['speed']] for p,a in A['personas'].items()]))
w('推进用真实排怪定时、速度与估算思考/寻宝时间，失利时截短并不领箱；重玩只收重玩金及以前错过的固定箱、前哨。参数含额外思考、失败技能因子、每小时开包量、目标田块等，见assumptions.json。账本逐笔检查余额、首胜、唯一箱和幂等，战斗中的4+4粮不是永久金。六个技能机台分新手/普通/熟练，D/E另有中性固定票价游玩两种虚拟随机机台的情景，按逐轮实际余额截断；不优化押注，不用理论返还率当稳定时薪。开包尊重保底、角色不重、首卡回收与页面首集。')
w('## 首次消费、核心里程碑与通关')
w(table(['人群','首个可购买心愿(h)','实际首单外观(h)','核心首阶/全阶(h)','G300用时 P10/P50/P90(h)','G300余额','通关时战斗阶%'],[[p,f(a['first_affordable_wishlist_hours']['p50']),f(a['first_outfit_hours']['p50']),f(a['core1_hours']['p50'])+'/'+f(a['core_hours']['p50']),trip(a['g300_hours']),f(x['balance']),f(x['talent_pct'])] for p in pids for a,x in [(co['0',p],r(p,'g300'))]]))
w('首个可购买心愿指初始合法首选既解锁又够钱；实际购买按预算和访问间隔执行，不能等同实际穿搭。核心是7个通用节点，首阶55,800，全阶145,800；全部战斗是普通+伙伴专精共122阶，不含小院。小时为到达样本条件分位，—表示无人到达；到达数与稀疏组样本见cohorts。')
w('### 主线优先型（A，方案0）的关卡资产')
w(table(['关卡','用时h','总到账','总支付','现金P10/P50/P90','累计含已付资产','战斗阶%'],[[n,f(x['hours']),f(x['income']),f(x['spend']),' / '.join(f(r('A','g'+str(n),q=q)['balance']) for q in ('p10','p50','p90')),f(x['asset_at_cost']),f(x['talent_pct'])] for n in (10,30,50,100,150,200,250,300) for x in [r('A','g'+str(n))]]))
w('总到账不含初始6000；含已付资产=现金+实付常驻商品/天赋/小院，仅作投入指标，不按目录价凭空补贴，不是可售净值。每一局的实际账本均守恒。')
w('### 混合型（B，方案0）按主动时间')
w(table(['节点','已过关','钱包','当下可负担且未购SKU数','已买','下个目标众数','按净产出估至少再玩min'],[[n,f(x['level']),f(x['balance']),f(x['affordable_count']),f(x['sku_count']),x['next_goal'],f(x['next_minutes'])] for n in ('h0','h10m','h30m','h1','h3','h5','h10','h20','h30','h50','h100','post') for x in [r('B',n)]]))
w('“至少再玩”是按当前缺口/历史每主动分钟估算的金币净产出，不考虑下一张图是否胜利或期间另买，不能作为订单到账时间。若没有产速且不足，记空。文本众数与其他字段中位不属于同一个代表玩家。理财瓶颈=现金<目标；过剩仅是一条监测规则：主动≥10h且现金≥max(10万,目标价×5)，不能证明玩家觉得无聊。')
w('### 日历节点（方案0，均取P50）')
w(table(['天','混合B进度/现金','收藏C进度/现金','陪伴F主动h/另计后台h','陪伴F进度/累计田产','新手G进度/失败次数'],[[n,f(b['level'])+'/'+f(b['balance']),f(cc['level'])+'/'+f(cc['balance']),f(ff['hours'])+'/'+f(ff['background_hours']),f(ff['level'])+'/'+f(ff['income_yard']),f(g['level'])+'/'+f(g['failed_attempts'])] for n in (1,3,7,14,30) for b,cc,ff,g in [[r(p,'d'+str(n)) for p in 'BCFG']]]))
w('F每天只有15分钟主动、另开8小时桌宠；其G300中位411主动小时等于约1645个这样的日历日。后段巨额余额是长期开机、扩畦、开托管且有额度的条件结果，绝非典型三十天挂机收入。关闭24h/3d/7d完全不长；后台与主动互斥。')
w('## 同种子四政策比较')
w('0真实；A把等级门槛≥100的战斗阶价×0.80且标价≤6000的常驻外观×0.85，不改首次/二次进化粮价；B在A上加入G003后一次可选的外观非现金抵扣（原价≤6000，最多4200，实际价不小于零，不找零）；C与B同钱，在G030之后有任一已买商品、胜过对应区域即登记区域纪念。印记只是资格实验，并非已制作新内容，更不折算留存。')
w(table(['玩家','10h现金：0/A/B/C','实际首外观h：0/A/B/C','G300战斗阶%：0/A/B/C','G300后10h印记：B/C'],[[p,' / '.join(f(r(p,'h10',k)['balance']) for k in '0ABC'),' / '.join(f(co[k,p]['first_outfit_hours']['p50']) for k in '0ABC'),' / '.join(f(r(p,'g300',k)['talent_pct']) for k in '0ABC'),' / '.join(f(r(p,'post',k)['region_mementos']) for k in 'BC')] for p in pids]))
w('## 通关以后')
w(table(['玩家','G300后10h余额','战斗阶%','已购/118','卡种/75','包数/重复卡','下一目标'],[[p,f(x['balance']),f(x['talent_pct']),f(x['sku_count']),f(x['card_unique']),f(x['card_open'])+'/'+f(x['card_dup']),x['next_goal']] for p in pids for x in [r(p,'post')]]))
w('延长观察：0、B各用头12个配对种子，G300后继续500主动小时。这个长窗用于区分预算受限与短期未达，不表示用户应再花500小时。')
w(table(['人群','0全战斗毕业 P10/P50/P90(h)','0达成/12','B毕业 P50(h)','B达成/12','0延长期已买/卡种'],[[p,trip(a['full_talent_hours']),str(a['full_talent_hours']['n'])+'/12',f(b['full_talent_hours']['p50']),str(b['full_talent_hours']['n'])+'/12',f(a['post_sku_count'])+'/'+f(a['post_card_unique'])] for p in pids for a,b in [(ext['0',p],ext['B',p])]]))
w('**有意义的后续目标**：5h看见第一位常用伙伴的养成与一件实际穿戴；10–30h重点分出常用阵容、地图宝箱和小院收藏；50h后降低后段必需成长挤出装扮的概率。通关后标记六区自己喜爱的打法与展示组合，比“把所有技能点满”更能服务偏好不同的人群。开很多包与收集很多卡不等价。')
w('## 模型不能证明什么')
w('没有把同价提升直接换算成真人成功率：替换阵容、学习节奏没有实测分布；不同报价沿同一推进种子正好隔离消费差。成功拆箱、守哨和重复挑战按概率，未假定全玩家都能或都愿集中清理。技能机台分段按时估产，不含首次里程碑；页面奖励假定真的查看领取。稀有卡/随机机台均有方差，不支持真实现金变现。F固定品种与照料习惯可能高估极长周期坚持度；ETA未包含预算再分配、收藏点数量也不能证明满意度。')
w('**M18隔离敏感性**：M16的118件金币常驻条目共1,147,500；另版M18新增60项393,600。全买共178件1,541,100，清单价约+34.3%，新档和主线并不因此多收入。这是确定性额外成本而非悄悄改写7人群基准。')
(BASE/'M17-玩家成长模拟与长期目标分析.md').write_text('\n\n'.join(l)+'\n','utf8')
