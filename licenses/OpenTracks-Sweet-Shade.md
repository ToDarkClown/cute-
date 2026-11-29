# Sweet Shade in Summer Noon — OpenTracks（原 DOVA-SYNDROME）

- 曲名：Sweet Shade in Summer Noon
- 作曲及音源权利人：松浦洋介（Yosuke Matsuura）
- 曲目页：https://opentracks.com/en/bgm/detail/22409
- 曲目编号：22409
- 发布日：2025-07-09
- 音源许可：https://opentracks.com/en/help/articles/license/
- 网站条款：https://opentracks.com/en/help/articles/terms/
- 游戏嵌入说明：https://opentracks.com/help/articles/game_trpg/
- 核对日期：2026-11-28

## 许可结论

OpenTracks 音频许可允许个人和企业、商业和非商业使用，作为其他主内容的背景音乐（BGM）嵌入作品。许可不收取使用费，也不要求显示版权声明或署名。作曲者可以另附条件，但本站的“禁止用途”优先。

本项目将本曲作为主线游戏背景音乐，属于“作为背景音乐使用”，不是以听音乐为主要目的的产品。游戏以 PCK 数据嵌入音源，不把 MP3 作为独立文件随安装目录散发。

## 必须遵守的限制

1. 不得把本曲作为产品的主要目的，或让产品的主要功能只是播放本曲。
2. 不得单独分发、转售、以素材包形式提供本曲，无论是否署名、是否商业。
3. 不得让最终用户能以音频文件形式轻易取得并复制原始音源。
4. 不得把本曲用于违法、政治、宗教或其他意识形态内容。
5. 不得单独发布本曲的乐谱。

## 本地文件

- `game/assets/audio/music/sweet_shade_in_summer_noon.mp3`（开发音源，已在 `.gitignore` 中排除）
- `game/assets/audio/music/sweet_shade_in_summer_noon.mp3.import`（Godot 导入记录）
- 运行时通过 Godot 的 `AudioStreamMP3` 播放；发行目录不额外附带 MP3 文件。

## 发行注意

当前 Windows 导出使用 `encrypt_pck=false`。PCK 中的音频仍可能被专用工具提取。许可禁止的是把音源作为可独立使用的音频产品分发；游戏内 BGM 的嵌入本身在许可范围内。若发行方希望进一步降低提取风险，可在正式发行配置中评估 PCK 加密或转码，但这属于发行加固，不是许可前提。不要在商店页、宣传素材或试玩版中单独提供本曲音频。
