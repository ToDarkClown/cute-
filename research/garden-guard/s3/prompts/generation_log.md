# S3 图像生成记录

2026-11-10，内置 image_gen；没有调用付费 API/CLI，没有其他作者素材。静态母版只作身份参考；动作分别生成，每格为独立生成姿势。最终处理是等列切片、统一动作条比例、128格脚底116、Lanczos缩小和透明留边，不镜像、不复制静态帧。

原始文件在 `../originals/`，最终处理副本在 `../final/`；`../processing.json` 记录逐格边界与缩放。游戏中实际与原四角色并排检查，静态母版本身不导入。原参考为原包 BigMouth_idle、Healer_Idle、LongNeck_idle、Fog_idle，原作者署名仍为 Haiyoooo；以下新增角色不署为原作者作品。

## 蘑菇母版（mushroom_master_candidate01.png）

Use case: stylized-concept. Asset type: original game character master design. Reference images show existing characters in the same game; match their simple soft flat 2D art, thin muted brown outline, warm cream/peach/sage palette, extremely simple brown eyes, rounded low-detail shapes. Draw ONE original mushroom guardian: squat cream dumpling body, peach pink mushroom cap with a few cream spots, short feet and small spore pouch. Fixed front three-quarter side view, full body, feet aligned, character occupying about 75 percent canvas, centered on truly transparent background. No scene, shadows on ground, text, watermark, armor, guns, black outlines, realistic shading, pixel art. Design must look like a small friendly creature, visually wider and lower than longneck. This is a single static master, not a sheet. Save the generated image and return local output file path.

## 蘑菇母版修订（mushroom_master.png）

Edit this mushroom character master. Preserve exactly its identity, proportions, cap spots, pouch and pose. Remove ALL glow, haze, blur, soft halo and shading outside the character silhouette. Use completely flat solid colors inside, crisp soft-brown outlines comparable to simple 2D game sprites. Truly transparent pixels outside. No drop shadow or background. Single centered character.

## mushroom_idle.png

Game sprite animation asset, reference is identity master only. Make a horizontal strip of exactly FOUR equally spaced full-body frames of this same cream mushroom creature with peach spotted cap and sage spore pouch. Four idle breathing poses: neutral, body gently inflates eyes open, soft eyes half closed on exhale, neutral eyes opening. Same cap spots, anatomy, colors, scale, front three-quarter view. Foot baseline identical in all 4 cells; no camera movement. Every frame complete and separate, with generous transparent spacing and no overlap. FLAT solid fill, thin muted brown outline. CRISP CUTOUT alpha silhouette. NO glow, NO halo, NO blur, NO ground, NO shadows outside silhouette, NO lettering, NO grid lines. Truly transparent background. Uniform square cells arranged in a single row.

## mushroom_attack.png

Game sprite sheet of the referenced original cream creature with peach spotted mushroom cap and sage spore pouch. Exactly SIX full-body distinct frames, evenly spaced ONE horizontal row. Attack action left to right: 1 crouch anticipation; 2 raise pouch and tilt cap back; 3 squeeze pouch forward; 4 release three pale spores with wide eyes and extended arm; 5 recoil cap tilted forward and eyes squeezed; 6 recover to neutral. Do not just translate the same drawing. Keep cap spot identity, body proportions, one pouch, same facing and scale. Each complete silhouette fits own separate square cell, generous transparent gaps. Same foot baseline. Flat solid warm pastel game sprite, thin muted brown outline. CRISP cutout, truly transparent background, NO glow, NO halo, NO cast shadows, NO text, NO lines or scenery.

## mushroom_hurt.png

Game sprite strip exactly TWO equally spaced full-body frames, one horizontal row, of same original mushroom creature in reference. Hurt animation, gentle surprise without death: first frame recoil slightly with wide oval eyes, arms close and cap tilted; second frame scrunch face briefly and relax arms. Keep peach spotted mushroom cap, cream body, one sage pouch, feet, same size, same facing. Feet on same baseline, generous transparent margins. Simple flat pastel fills and thin muted brown outline, crisp silhouette. NO halo, glow, ground shadow, background, text or grid lines. True transparency.

## mushroom_celebrate.png

Exactly FOUR full-body frames in one evenly spaced horizontal row of this same original peach spotted mushroom guardian with cream dumpling body and sage pouch. Celebrate animation: 1 eyes smiling arms starting to lift; 2 happy eyes closed arms raised cap bobs slightly up; 3 little joyful lean to right with pouch lifted; 4 relaxed happy return. Same identity, cap spots, view, body scale, two feet and two arms, one pouch. Distinct joyful gestures, not translations or mirroring. Keep feet baseline consistent except tiny intentional bounce. Transparent safety gap around each frame. Flat simple pastel sprite, muted brown outlines, crisp alpha cutout. NO glow, halo, shadow, ground, text, borders, extra characters.

## bell_master.png

Original game character master for same soft simple flat 2D vegetable-garden world as references. ONE little bell dumpling creature: round cream body, small brown eyes, short little feet, two small arms, sage-green leaf sling pouch worn across body, and ONE small warm-gold bell held near its chest. Rounded living creature, distinct from the existing mushroom and healer, no human costume. Fixed front three-quarter side view, full body, centered occupying 75 percent canvas. Soft muted brown fine outlines, flat warm cream and pale green palette, very low detail, no realistic lighting. CRISP CUTOUT alpha silhouette with true transparency outside, NO glow, haze, ground shadow, scenery, text, armor, staff or coins. This is a single neutral static character master.

## bell_idle.png

Production game sprite strip of exactly FOUR full-body frames in ONE horizontal row, equally spaced separate cells. Use reference identity: same round cream bell-dumpling, top three soft scallops, sage leaf sling pouch, exactly ONE little warm-gold bell held near chest, tiny feet, two arms. Idle breathing sequence neutral, gentle inhale, eyes softly close on exhale, neutral eyes open. Keep anatomy, scale, proportions and same front three-quarter view. Feet on fixed baseline. Simplify into flat pastel fills matching soft 2D sprites. CRISP cutout true alpha background, no halo, no glow, no outer shadows, no ground, no scenery, no lettering or grid lines. Generous transparent safety margins in every cell.

## bell_attack.png

Production game sprite animation strip: exactly SIX separate full-body frames, ONE evenly spaced horizontal row. Preserve reference character: cream round bell-dumpling, three soft scallops at top, sage leaf sling pouch, exactly ONE warm-gold bell, two arms and two tiny feet. Attack here means gentle rhythmic bell support, no weapon: 1 brace body with bell at chest; 2 raise bell outward to right; 3 gently swing bell to left with slight torso tilt; 4 swing back right releasing two simple pale-gold sound arcs; 5 bell slows as creature smiles eyes closed; 6 bell returns to neutral at chest. Distinct arm and bell poses, same scale, same facing, fixed feet baseline. Flat soft pastel fills, thin muted brown outline. Complete characters each in separate cell with generous true transparent gaps. NO glow, NO halo, NO shadow, NO text, NO grid lines, NO scenery, no extra bells.

## bell_hurt.png

Game sprite animation strip exactly TWO complete full-body frames, one horizontal row equally spaced. Reference identity must remain: round cream bell-dumpling with three top scallops, sage leaf sling pouch, one warm-gold bell held at chest, short feet and two arms. Gentle hurt reaction: first frame eyes widen, arms hold bell close, body tilts back slightly; second frame eyes squeeze in surprise, body relaxes. No death or injury. Same scale and fixed foot baseline, front three-quarter view. Flat simple warm pastel fills with muted brown thin outline, crisp alpha cutout, true transparent background, no glow or halo, no cast shadow, no text, no grid or scenery. Leave generous transparent margins.

## bell_celebrate.png

Game sprite strip exactly FOUR full-body frames, one horizontal evenly spaced row. Same reference bell-dumpling identity: round cream body, three soft top scallops, two brown eyes, sage leaf sling pouch, ONE warm-gold bell, two arms two small feet. Celebrate animation: 1 smile and lift bell; 2 eyes happy closed with bell raised; 3 cheerful body lean and free arm wave; 4 return bell to chest contented. Do not mirror or translate copies, use distinct small arm gestures. Keep scale, body proportions, same facing, fixed foot baseline except slight intentional bounce. Flat simple pastel sprites with muted brown outlines, complete alpha-cutout silhouettes, generous transparent safety margins. No glow, no halo, no shadow, no scenery, no text or grid lines.

## spore_burst.png

Game VFX sprite asset, no character. Exactly FOUR equally spaced effect frames ONE horizontal row, square cells. A soft pale-peach spore burst for this mushroom guardian's range attack, thin warm-brown linework with cream and pale sage accents. Frames: 1 three tiny clustered spores; 2 spores separate around small soft puff; 3 wider circular scatter of six round spores and small cream petal puffs; 4 fading sparse small spores. Readable at 128x128 per cell, generous empty transparent safety border. Hand-drawn flat simple shapes, not realistic smoke or light. Distinct expansion sequence, no extra projectile or mushroom character. True transparent background, no black or white plate, no glow/halo, no ground shadow, no text, no grid.

## bell_wave_candidate01.png / bell_wave.png（采用）

Production 2D game VFX sprite strip. Exactly FOUR equally spaced square frames in ONE horizontal row, no characters or physical bell. Pale warm-gold rhythmic support sound waves, clearly gentle speed buff rather than a damage explosion. Frames: 1 small pair of curved arcs around center; 2 two expanding incomplete rings; 3 wider three broken circular arcs with two tiny music-like leaf marks; 4 sparse fading outer arc fragments. Thin muted warm-brown soft linework, flat pale gold and cream, low detail, consistent centered origin. Transparent empty border in each separate frame. TRUE alpha transparency, no halo, glow, realistic lighting, solid background, text, grid, symbols resembling letters, or cast shadows. Designed to be downsampled to 128x128 cells.

## bell_wave_candidate02.png（保留候选，未导入）

Clean flat game sprite sheet, exactly FOUR frames in a single row, one frame per equal square cell. Each frame is made ONLY of opaque solid simple crescents with warm muted brown thin outlines and pale cream-gold fill. A gentle sound ring growing from small to large: first small opposing crescents, second medium opposing crescents, third large opposing crescents plus one small leaf, fourth two short outer arc fragments. NO gradients, NO transparency inside painted shapes, NO texture, NO glow, NO particles, NO sparkles, NO blur, NO haze, NO fading, NO drop shadow. Outside the solid shapes is truly transparent alpha. No background, no text, no lettering, no musical notes, no grid. Generous transparent borders; centered frames. These are four very simple vector-like hand-drawn bitmap effect frames, for a soft pastel garden game.

候选1在游戏底色上合成干净，保留其更清楚的扩散顺序；预览中的彩色边点的alpha主要是1，不等于可见噪点，不据黑底预览错误删改源图。

## spore_projectile.png

ONE tiny projectile icon for a soft hand-drawn garden game. A small cluster of THREE cream and pale-peach round spores with muted brown thin outlines and one tiny sage accent, traveling toward right. Single centered cluster only, no character, no launcher. Flat low-detail solid pastel colors, readable downscaled to 64x64, generous transparent margin. True alpha background. No glow, halo, texture, haze, ground shadow, lettering, text, borders or scenery.

## haste_mark.png

Single tiny temporary haste buff mark for a soft pastel 2D garden game. Two small upward curved chevrons shaped like sage leaves, with one small warm-gold dot below, expressing a gentle rhythm and quicker attacks. Thin muted brown outline, flat cream/sage/gold palette, extremely simple readable silhouette at 32x32. Centered symbol with generous transparent margins, true alpha transparency. No bell object, coins, shields, snowflakes, letters, numbers, text, glow, haze, halo, shadow or scenery.

## 处理和审核

头像从各自idle首格缩到96格，不另画不同身份。每只角色4/6/2/4帧逐格检查，动作包含眼睛、手臂、帽子或铃铛的变化；攻击序列不是整张平移。四个效果PNG使用生成源，两个四格效果统一缩放并保持扩散尺度；64/32格图标居中留边。脚底登记与最终哈希在实际清单及processing.json。原始生成输出全部只读留存；制作脚本不重写S1/S2清单。
