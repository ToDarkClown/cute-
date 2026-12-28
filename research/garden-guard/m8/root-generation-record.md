# M8 原创角色图像生成与处理记录（DOT 主控）

2026-12-26 主控使用内置 ImageGen（实际图像生成，非程序绘制），参考项目方授权工作区角色原画，生成隔离开发原创变体。原图不覆盖。每张完整母版实际 RGBA，PNG 原字节保留。对实际原图生产权利不追加商业放行保证；历史来源与许可继续按原登记审查。下列为当时实际提示词的主要内容（生成操作输入均指向原PNG）。研究目录内另由切帧审计记录脚点、实际缩放、杂色剥离、逐姿态及图集 SHA。

统一制作提示：production-ready transparent 2D sprite atlas; precise 4 rows x 4 columns grid, no lines/labels/numbers; alpha transparent; exact original identity, warm brown outlines, pastel peach hand-painted watercolor, same cozy garden tower defense style; each row full distinct evolved model (A E1, A E2, B E1, B E2), each column idle, wind-up, release, defeated; retain silhouette/foot baseline, common perspective and large gutters; never use mere color swaps, crowns, shoulder armor, gems, extra wings or glowing geometric overlays; no third-party branding, real people or scenery. Each variant is generated raster artwork, never program geometries as body.

|原始母版（sources/）|原始参考（相对game/assets/）|生成后RGBA尺寸|SHA-256|
|---|---|---|---|
|deepseek.png|garden_guard_s5/battle/deepseek/idle.png|1261×1247|e5671c5ca8986b8aee3a97c94aa9e8dce72d1b058d889487470e027a21046177|
|healer.png|brown_bunny/Creatures Animated/Healer/Healer_Idle.png|1245×1263|63540390f436252a258bc204ca16a462aefe5e1ac10634bb49adf00864b203b8|
|bigmouth.png|brown_bunny/Creatures Animated/Big Mouth/BigMouth_idle.png|1261×1247|a3967e79c68223cdfb867dfd499b50e2bd9806a451da88efc71bb94cfc5f0a07|
|longneck.png|brown_bunny/Creatures Animated/Long neck/LongNeck_idle.png|1226×1283|0b2a9f6086f866ae79df35b5eb6fd6715e33d43c36b7a777d6e548825c509f7e|
|bell.png|garden_guard_s3/actors/bell/idle.png|1247×1261|d561bbea46b3d2623c25f3f1b0c5ffa6f3b5f2160022a8278bac09cd0418ba15|
|claude.png|garden_guard_s5/battle/claude/idle.png|1263×1246|47375d3ca0e3ec3d475c54a558d62c58f8ab68c5141ee370f1ed8cd8eef51b7d|
|source-variants/root/claude_death.png|本轮 claude.png 四形态作精确参考|1536×1024|8fb02de12d4454e3509dc533d54b6d1deb31eb9ab2546d98fe1b5de48aab00a2|

## 分角色提示词要点

- 鸡太美：EXACT cream-feather basketball chicken with red comb, dark eyes, blush, overalls and basketball, no real celebrity likeness or brand. A: sturdier rebound athlete, broader feathered shoulders, confident forward stance and compact amber ball → stronger fanned crest, muscular feather silhouette and bold athletic form. B: agile controlled dribbler, narrow sweeping wings, aerodynamic crest → flowing dramatic swept crest/tail, curved wings, precision dribble. Windup, throw follow-through and defeated slumped with same form. 
- 医师：exact cream bunny leaf healer holding branch, round, tiny eyes and peach cheeks. A: naturally grown branching double leaf collar and two-pronged budding staff → lush layered leaves with three pale blossoms and branching sprout for several recipients. B: closed organic life-bud body, chest leaf wrap → petal-shield blossom naturally unfurls from shoulder/body, protective curled leaf silhouette. Raise sprouted branch, extend leaves, defeated slumped. 
- 大嘴：peach blob with enormous rounded head/lips, little short hind body/legs. A: broad jaw, muscular forward body, visible rounded teeth in open mouth → double-lobed stronger jaw, forward ridge, real legs. B: broad squat shelter animal, organically formed shellfolds → integrated scalloped thick overlapping protection, grounded wide stance. Bite and brace, open mouth, defeated low slumped; no literal shield or armor.
- 长颈：coral pink long-neck creature, long cream neck and wide leaflike veined ears. A: pointed outer leaf blades and layered neck leaves → larger segmented pointed leaf ears. B: narrow swept-back antenna-like leaves and focused aim → upward folded inward-curving ears and focused head/brow, no mechanical weapon. Aim, ear-blade release, ears fold while defeated. 
- 铃铛：small fluffy cream bunny with tiny golden bell and green leaf satchel. A: paired ringing structures on fuller cheek/ear shapes → larger organic double resonator body, bouncing scalloped crest. B: heavier rounded body and fur cup embracing chest bell → broad integrated rounded layered shoulder/chest silhouette, embedded deep bell. Distinct bell-ring pose with real body movement and lower exhaustion pose; no external armor.
- 猫：orange cream tabby, expressive large head, triangular ears, tiny paws and curled tail. Remove all paper/seal/tissue box; fire-carrot thrower. A: broad thick layered flame-fur lobes mane/tail → huge curling fire-shaped tail and strong spread flame-fur body. B: lean slick narrow tapered ear/tail, ember fur → elegant sweeping two-tip tail, refined wispy fiery cheek/ear shapes. Windup, forward paw throw follow-through. Initial generated fourth pose closed-eye upright did not meet downed motion requirement; produced supplementary 2×2 genuine lying poses, one per exact same form, low head, belly/side, closed eyes, tails low, no carrot/no glow/no gore. Distinct supplied source preserved.
- 颜色与透明度：原始图透明区域有低 alpha 色彩噪声，不能只依据工具透明背景显示判断。使用实际像素连通和低 alpha 校验、米色底检查、共同脚点裁切。火萝卜飞行单独由真实事件绘制，避免释放帧中的独立飞萝卜与战斗弹道重复。

雾团与蘑菇另附各自产出者源图及提示词条目，后续统一索引。所有生成图均仅供M8隔离开发，由用户最终试玩裁决。


## 最后两守卫（主控真实生成，已预览）

|原始母版|原始参考（相对game/assets/）|RGBA尺寸|SHA256|
|---|---|---|---|
|fog.png|brown_bunny/Creatures Animated/Fog/Fog_idle.png|1448×1086|eae40efedb32b2c16a96c161e16a37b6450f3580da48dbb5ab46589344a26fd1|
|mushroom.png|garden_guard_s3/actors/mushroom/idle.png|1217×1293|7bebdb44158524534183d955664cef9850770132db4ca4c8792520c1374e981e|
- 雾团：cream-peach tiny closed-eye cloud blob; A1 broader two-layer fluffy cloud, naturally blue-grey saturated underside; A2 dramatically billowing three-layer lower folds and broad heavy cloud silhouette. B1 lighter teardrop horizontal swept curling tail; B2 organic spiral body ridge and long wind curl, different silhouette. 四实际动作：idle float / compress and lift / active rain stretched underside / deflated downed closed eye。雨滴由真实游戏事件绘制，不把原本体复制成第二只。
- 蘑菇：exact creamy plump pink-red spotted cap guardian and small jar. A1 thicker red-peach raised volcano-like cap with natural wavy rim and sturdier base; A2 lobed dome with natural fracture-like radial ridges and warm gills suggesting pressure. B1 organically clustered two cap lobes and small fungi integrated in stem; B2 lush multilayer cap fan and organic tiers of tiny fungi, branching silhouette. 四实际动作：idle / draw back / empty-paw release / lowered cap and slumped body。独立小炸弹由真实弹道绘制，不重复烘在释放图。

雾菇同前七版使用内置 ImageGen、透明RGBA、主控预览，工作区原图作参考，不追加第三方新来源。

