# S5 守卫商城伪装皮肤

## 第二次动作制作

每套在 `revision2/` 下增加三张透明母版，分别提供移动与战斗衔接、进食与摸摸、睡眠与起落。制作时对照原皮肤逐帧读取落点，并参考原造型的站立头高校准新姿势。站立、跨步、蹲下和侧躺各保留自己的姿态高度。贴图仍使用站姿以外的完整轮廓，包括鱼尾、飘发和战斗斧头。

同一动作的每个帧位使用不同的原画编号。走路六帧由着地、承重和经过三阶段组成双侧循环。睡眠各帧保留贴地位置，变化集中在呼吸和手部。克劳德原有配色遮罩和四套的头饰锚点随新帧重新计算。

`revision2/generation_prompts.json` 记录补画的内置图像生成提示，`revision2/head_landmarks.json` 记录人工复核的头部比例，`revision2/manifest.json` 登记新版动作与部署图。旧版母图、登记和批准文件保留供追溯。运行 `python -X utf8 tools/prepare_s5_shop_disguises.py` 可在 `tmp/s5_disguise_revision2/` 重建帧条与逐帧预览，脚本只写暂存目录。

## 初版设计与来源

四套整套皮肤沿用 S5 金币商城的购买、衣柜和搭配流程，每套 60 金币。适用守卫解锁后可购买，战斗与生活模式共用所有权和装备记录。

- **伪装成大肥鱼的Gamini**采用图 1 的蓝紫长发、猫耳、异色瞳和星饰。尾部保留大肥鱼的蓝色双叶鱼尾。
- **伪装成大肥鱼Gqt**采用图 2 的白发、龙角和白紫裙装。尾部保留同款双叶鱼尾。
- **伪装成克劳德的可可**采用图 3 右上的金发双马尾与黑色哥特裙装，保留克劳德的小橙花发饰。
- **伪装成克劳德的豆宝**采用图 3 右下的深棕短发与黑色便装，保留同款小橙花发饰。

每套的 `main.png` 和 `interactions.png` 是内置图像生成工具输出的透明九格母版。提示以用户参考图提取造型，并以原版大肥鱼与克劳德的高清待机画面约束比例、暖色描边和赛璐璐上色。主母版依次包含待机、两步步态、蓄势、攻击、受击、庆祝、进食和睡眠。互动母版依次包含眨眼、过渡步、技能、摸摸、被提起、落地、犯困、入睡和侧卧。

`tools/prepare_s5_shop_disguises.py` 记录各个动作的姿势顺序。生成过程使用母版的关键姿势和轻量位置与尺寸调整组成完整序列，并按原动作各帧的落点和透明画布对齐。四套保留 80 条动作、312 个帧位，生活资源使用 512 像素帧。配饰使用新头部锚点，克劳德的现有配色使用新服装遮罩。

`manifest.json` 记录母版、部署图、动作表与商品数据的哈希。旧 S5 和既有商城的批准文件保持冻结，新增事实由 `tools/policy_garden_guard_s5_shop_disguises.json` 独立校验。

## 内置图像生成提示

主母版使用以下共用提示，再追加对应的造型描述。输入依次为用户参考图和原版两位守卫的待机图。

```text
Generate a transparent game sprite atlas, 1536x1024 or 1536x1536, EXACTLY 3 columns × 3 rows with evenly spaced cell centers at 1/6, 1/2, 5/6 of both axes. One complete isolated chibi per cell, separated by generous transparent gutters, completely within its cell. No text, no props floating outside the character, no shadow plane, no background. The last reference is STYLE ONLY: match its huge round head, short chunky 2.5-head proportions, flat warm subtle cel shading, thick warm brown outlines, cute calm little face, highly legible at 100px. First reference is the design source as described. Same exact character, color and outfit in every pose. Large pose changes with consistent head scale, all facing slightly screen right except sleeping. Strict cell order: top row (1) upright idle both feet grounded, (2) right-facing brisk walking with left foot forward, (3) right-facing brisk walking with right foot forward. Middle row (4) right-facing action wind-up arm drawn back, (5) rightward attack arm extended and torso leaning forward, (6) recoiling with squeezed eyes and hands tucked up. Bottom row (7) cheerful two-hand wave and a little hop, (8) holding and nibbling a little orange carrot, (9) lying curled asleep seen in three-quarter side view, closed eyes.
```

- Gamini disguise from reference 1: cat ears, long vivid indigo to orchid waves and side buns, big multicolor star hairclip, pink left eye and gold right eye, navy purple and white star idol dress, white ruffled socks. Required in EVERY pose: original DeepSeek's thick slate-navy smooth two-lobed FISH / whale fluke, visible to the lower back side, like the left character of style reference. Only this one tail.
- Gqt disguise: white-lilac wavy hair, white segmented dragon horns, lavender eyes, lavender tassel knot hair ornament, layered white/soft lavender cloud dress and white shoes. Required in EVERY pose: original DeepSeek's thick slate-navy smooth two-lobed FISH / whale fluke, visible to the lower back side, like the left character of style reference. Only this one tail, no scaly dragon tail or wings. Use warm purple outlines and clear silhouette.
- Coco disguise based on TOP RIGHT blonde gothic character only: honey-blonde long twin ponytails, black bat-wing bows, blue eyes, black frilled goth dress with burgundy lining and small gold seams, black boots. Keep one SMALL distinctive original Claude orange daisy hairpin, from the right character of the style reference. Attack poses use a tiny handheld black-gold crescent axe, visually contained within cell; other poses keep focus on the character. No other characters.
- Doubao disguise based on BOTTOM RIGHT short-bob character only: dark brown straight asymmetrically side-parted chin-length bob, brown eyes, plain black crew-neck T-shirt, narrow black trousers and black slip-on shoes. Simplify the source to exact 2D chibi game style. Keep one SMALL distinctive original Claude orange daisy hairpin from right character of style reference; all remaining design is the dark-bob character. No other characters.

前三套互动母版以各自的主母版为输入，使用以下共用提示并追加一句角色特征约束。

```text
Create a NEW supplemental transparent PNG sprite atlas with the same one chibi character as the attached reference sheet, same body proportions, outfit, hair and accessories, same palette and thick soft outlines. EXACTLY 3x3 evenly spaced isolated cells. Generous transparent gutters. No letters, text, sleep symbols, particles, floating accents, ground, shadows or backgrounds. 3 rows, each left to right. First row: (0) upright facing slightly right relaxed blinking half closed; (1) walking in profile to the right with feet crossing under body, in-between step; (2) right-facing open palm skill cast with a very different pose from normal attack. Second row: (3) bashful eyes closed enjoying a pat, small smile and hand near cheek; (4) dangling legs, arms held up as if picked up by invisible hand, feet close, wide eyes; (5) squat with bent knees and arms lowered to brace a landing. Third row: (6) upright drowsy eyelids drooping and hand to mouth, (7) seated on floor leaning sideways beginning to curl into sleep, closed eyes; (8) lying on ground on their side asleep, whole horizontal chibi clearly seen.
```

- Gamini 与 Gqt 追加 “The thick smooth slate-blue two-lobed DeepSeek fish fluke must be clearly visible in all nine cells including side-sleep, physically attached to back and sticking out behind lower body. Only that tail.”
- 可可追加 “Keep their small orange Claude flower hairpin highly visible including side-sleep.”

豆宝互动母版以豆宝的主母版为输入。

```text
Draw a NEW supplemental transparent PNG sprite atlas with the same one dark brown short side-parted bob chibi girl as the attached reference sheet, plain black T-shirt, black trousers, black shoes, little orange daisy hairclip, thick warm dark outlines. EXACTLY 3x3 evenly spaced isolated cells. Generous transparent gutters. No letters, text, ambient symbols, particles, floating accents, shadows or backgrounds. 3 rows left to right: (0) upright relaxed blinking half asleep; (1) walking to the right with feet crossing, an in-between step; (2) right-facing open palm skill cast, body leaning and one foot raised. Second row: (3) bashful eyes closed enjoying a pat, small smile, hand near cheek; (4) dangling legs and meager arms upheld as if picked up by invisible hand, wide eyes; (5) squat with bent knees and arms lowered to brace a landing. Third row: (6) upright drowsy eyelids drooping and hand to mouth; (7) seated on floor leaning sideways beginning to curl into sleep, closed eyes; (8) lying on ground on their side asleep, whole horizontal chibi clearly seen. Keep small orange Claude flower hairpin highly visible in every pose. Exact same design and style as reference.
```
