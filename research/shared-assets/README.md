# 新方案可复用的字体与声音

这些是从8973c45完整快照提取的输入素材，不是Godot工程。S1按asset_plan.json复制到游戏的assets/fonts和assets/audio，并保留来源与许可；运行时不得直接引用research目录。

- fonts/noto_sans_cjk_sc_regular.otf：未修改的Noto Sans CJK SC Regular；完整SIL Open Font License 1.1见同层OFL.txt。原记录来源为https://github.com/notofonts/noto-cjk/tree/main/Sans/OTF/SimplifiedChinese。
- audio/：click、sow、water、harvest、care、guard、raid、order、night九个音效及garden_loop背景音乐。原文件内容不变。
- tools/prepare_audio.py：保留这些音频的原正弦波、包络与五声音阶生成算法，已删除旧游戏图片、动画和规则导入。可自由用于本项目、修改和分发，没有外部录音或采样。

S1的battle_loop.wav尚未制作。不得把旧音频保留说明当作新战斗音乐已交付。
