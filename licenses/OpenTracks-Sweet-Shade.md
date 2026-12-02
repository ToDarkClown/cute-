# Sweet Shade in Summer Noon — OpenTracks（原 DOVA-SYNDROME）

- 曲名：Sweet Shade in Summer Noon
- 作曲及音源权利人：松浦洋介（Yosuke Matsuura）
- 曲目页：https://opentracks.com/en/bgm/detail/22409
- 曲目编号：22409
- 发布日：2025-07-09
- 音源许可：https://opentracks.com/en/help/articles/license/
- 网站条款：https://opentracks.com/en/help/articles/terms/
- 游戏嵌入说明：https://opentracks.com/help/articles/game_trpg/
- 核对日期：2026-11-28、2026-12-03

## 许可结论

OpenTracks 音频许可允许个人和企业、商业和非商业使用，作为其他主内容的背景音乐（BGM）嵌入作品。许可不收取使用费，也不要求显示版权声明或署名。作曲者可以另附条件，但本站的“禁止用途”优先。

本项目将本曲作为可选的本地主线背景音乐。源码签出不含音源，主线会使用项目自有背景音乐。提供授权原音源并完成 Godot 导入后，可以在开发预览中使用该曲。

## 必须遵守的限制

1. 不得把本曲作为产品的主要目的，或让产品的主要功能只是播放本曲。
2. 不得单独分发、转售、以素材包形式提供本曲，无论是否署名、是否商业。
3. 不得让最终用户能以音频文件形式轻易取得并复制原始音源。
4. 不得把本曲用于违法、政治、宗教或其他意识形态内容。
5. 不得单独发布本曲的乐谱。

## 本地文件

- `game/assets/audio/music/sweet_shade_in_summer_noon.mp3`（开发音源，已在 `.gitignore` 中排除）
- `game/assets/audio/music/sweet_shade_in_summer_noon.mp3.import`（Godot 导入记录）
- 开发预览通过 Godot 的 `AudioStreamMP3` 播放。正式 Windows 导出预设排除这首曲目。

## 发行注意

当前 Windows 导出使用 `encrypt_pck=false`。若重新考虑发行此曲，先核对音源防提取措施。上游说明提供了系统受限时的替代条件，包括在游戏使用条款中禁止提取后另用、要求用户遵守并处理违规。发布时也要检查实际包内容。 [OpenTracks 游戏嵌入说明](https://opentracks.com/help/articles/game_trpg/#15)
