# 第三方许可归档

本目录保存《守住萝卜田与桌边团子兔》实际使用的第三方代码、素材、字体、音乐和引擎的完整许可文本与来源说明。发行时由 `tools/license_registry.py` 把已登记的文件复制到安装目录的 `licenses/` 下，并生成 `COMPONENTS.txt`。

## 文件索引

| 文件 | 对应组件 | 许可 |
| --- | --- | --- |
| `Kokoro-Apache-2.0.txt` | 水果机普通话播报（Kokoro-82M-v1.1-zh / zf_001，随包仅含合成音频） | Apache-2.0（模型与音色） |
| `Godot-and-third-party.txt` | Godot Engine 4.7.2 及内置第三方库 | MIT 及各内置组件许可 |
| `Noto-CJK-OFL.txt` | Noto Sans CJK SC Regular | SIL OFL 1.1 |
| `Brown-Bunny-source.md` | Brown Bunny Sprites（Haiyoooo） | 作者自定义许可，要求署名 |
| `KuroCat-MIT.txt` | KuroCat 打字模式代码 | MIT |
| `KuroCat-source.md` | KuroCat 来源、改动范围与角色边界 | 说明文件 |
| `Skill-Tree-Kit-MIT.txt` | Godot Skill Tree Kit | MIT |
| `Godot-Slot-Machine-MIT.txt` | Godot-Slot-Machine | MIT |
| `Pinhead-MIT.txt` | Pinhead 挡板弹簧 | MIT |
| `Arcade-Bubbles-MIT.txt` | godot_bubbleshooter（Civax） | MIT |
| `Arcade-Breakout-MIT.txt` | godot-breakout（Mads） | MIT |
| `Shapita-Foil-MIT.txt` | Card Shop Lite 两份 Shader | MIT |
| `OpenTracks-21845.md` | 秘境の地及全曲共用的日文音源许可原文 | OpenTracks 自定义许可 |
| `OpenTracks-22744.md` | 萤火幽林 | OpenTracks 自定义许可 |
| `OpenTracks-23333.md` | 游乐园大厅 | OpenTracks 自定义许可 |
| `OpenTracks-23634.md` | 金秋丰收镇 | OpenTracks 自定义许可 |
| `OpenTracks-Sweet-Shade.md` | Sweet Shade in Summer Noon | OpenTracks 自定义许可 |
| `OpenTracks-24105.md` | Dappled Afternoon · 小院第二首轮播曲 | OpenTracks 自定义许可 |
| `OpenTracks-24146.md` | Margaret · 主线整备阶段配乐 | OpenTracks 自定义许可 |
| `OpenTracks-23973.md` | BGM - 174 - Snow Puppet · 主线雪地战斗 | OpenTracks 自定义许可 |
| `OpenTracks-24095.md` | 星座の旅 · 主线夏季战斗 | OpenTracks 自定义许可 |
| `OpenTracks-23958.md` | Answer Quizman · 主线首领波 | OpenTracks 自定义许可 |
| `OpenTracks-Becoming.md` | The Slow Art of Becoming · 小院 | OpenTracks 自定义许可 |
| `Radish-Sky-sources.md` | 萝卜空战设计参考与素材来源 | 说明文件 |
| `manifest.json` | 机器可读的第三方登记与发行阻断项 | 内部审计登记，不随发行复制 |

## 维护规则

1. `manifest.json` 是唯一登记源。新增第三方代码、插件、字体、音频或图像时，先在这里登记，再写代码或导入资源。
2. A、B、C 类必须有完整许可文本或作者书面许可说明；只写文件名或 GitHub 链接不算完成。
3. `license_file` 指向的文件必须真实存在；`pck_path` 指向的文件必须被 `game/export_presets.cfg` 的 `include_filter` 覆盖。
4. `blockers` 中的条目在解决前不得进入商业发行包。`tools/check_licenses.py` 默认在存在阻断项时返回非零。
5. 仅作设计参考、没有复制代码或素材的项目登记到根目录 `THIRD-PARTY-REFERENCES.md`，不要伪造许可证依赖。
6. `manifest.json` 含未决权利事项，只用于内部审计；发行目录由 `tools/license_registry.py` 生成 `COMPONENTS.txt`，不复制本文件。
