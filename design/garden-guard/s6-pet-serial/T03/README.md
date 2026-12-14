# T03 · 雾团的完整轮廓与视线

2026-12-14 · Win10，Godot 4.7.2 / Iris Xe。执行起点 `b5cbafce` + P01–P08、T01、T02 原有工作区。**雾团脸与主体专项通过，项目全检仍阻塞，实施者自查不是独立 QA。**

![T03 正式视图 1×](face-1x.png)

按 100% 看，每格 268×282。第一行：待机、向左看、向右看、眨眼。第二行：浮动低点、高点、开心、原有静态睡姿入口。第三行：减少动作，分别在 0.20、3.54、12.30、27.20 秒切换输入目标，像素完全相同。截图来自正式 `s5_typing_view.gd` 的隔离视口，不是设计合成或真人桌面截屏。

- 原图 [T01 第二行](../T01/reference/pose-1x.png) 闭眼，下缘由桌沿切平。现在 [三伙伴对照](pose-1x.png) 和 [睡醒对照](state-1x.png) 中雾团睁眼，双瓣底缘完整，脸随视线偏移，桌子和桌面投影不随云身上下跑。主轮廓与 [T02 B 稿](../T02/B-1x.png) 同源。
- **仍可见的旧问题**：手还是旧长臂，静态对照中部分手根与身体间有空隙；睡醒交叉淡变时两姿同时可见。该卡不改手运动、触发阈值、睡眠插值或第一击，分别交 T04、T05。未测真人输入、原生穿透、不同屏幕缩放、完整睡醒动作、性能或发行包。

## 涉及文件与来源

- 在 `tools/build_s6_typing_art.py` 按命名图元从 T02 的 `fog-B.svg` 拆件，保留项目 S5 原创伙伴身份，眨眼弧线按新眼距另绘。不是栅格裁图。鸡的 PNG 生成分支与原有素材分开，本卡只运行雾团分支。明确写 LF，不根据本机字节自动更新台账。
- 可编辑源件在 [parts/](parts/)，8 份源与 `game/assets/garden_guard_s6_typing/fog_*.svg` 逐字节一致。身体、笑脸和静态趴睡三张是真实替换，另外拆了单眼（左右共用）、闭眼、嘴、腮红和桌面投影。现有 3 份导入设定保持，新增 5 份导入均为 3×。两只小云手与握鼠手仅在设计源目录，尚未给运行时加载。
- `game/data/s6_typing_actors.json` 中只改雾团主体枢轴与脸部件和眨眼周期；`game/data/art_library.json` 仅增 5 个别名。原有轻浮动幅度 1.6 px。正式视图 `game/scripts/garden_guard/s5_typing_view.gd` 仅含云眼部件时改用完整轮廓，原剪切节点不重复显示，眼睛相对脸再跟随一点。眨眼周期 4.1 s，持续 0.12 s；低动态关闭注视偏移、浮动、眨眼与周期表情。
- 精确哈希在 [本次证据](audit.json) 和 `tools/policy_garden_guard_s6_typing.json`。T01 原先只差一个 LF/CRLF 的 body、smile、sleep 已改为真正的 B 稿文件，未改历史素材、S5 冻结规则或放宽校验。素材登记脚本先输出到临时目录，按 T03 增量合并《素材总登记表》和 `asset_registry.json`，不删除本机缺少的旧音频 `sweet_shade_in_summer_noon.mp3` 登记，也不覆盖其他许可及布局四份无关差异。总数按旧台账加五项，并不表示整份台账已与磁盘吻合。

## 两轮检查

[原始数值与逐帧哈希](face.json) · [可复跑的视图夹具](face_proof.gd) · [目录、全部文件哈希及失败记录](audit.json)

1. 每轮角色 216、打字合成模拟 110、T01 猫保护 213、雾团专项 76 项，均退出 0，用完即确认无残留引擎。两轮 T01 结果和雾团专项结果分别完全一致。对 T01 原始基线，猫每轮 36 格逐像素零差、鸡 36 格 RGBA 哈希相同，两者逐格轨迹完全一致。雾团 36 格均不同，原因是清醒时换用独立脸、完整新轮廓及静态投影；原睡眠入口替换静态贴图；交叉淡变在本轮仍是旧逻辑。
2. 实测眼区深色像素 262 → 78（待机 → 眨眼）；左右视线眼区重心 x=127.608 → 140.282。主体中央下沿 y=138–142，低动态 y=140，桌沿为 150。八个时点逐像素比对桌脚、桌面左侧、中央键盘、鼠标四个不受手遮挡的矩形；像素不变。初次校样的睡图下缘统计会误把桌面算作身体，已改成检查完全睡着、上部留空与脸部覆盖，睡姿下沿输出 −1，不作该阈值的证据。两轮正式专项均使用修正后的夹具。
3. **全检退出 1**，`s6_typing_art` 共 11 条登记通过，原三张旧 SVG 的换行不再阻塞。后续发现 11 个其他问题，未代为放行：P 线三个测试的跨目录路径与缺失引用共 6 个；S7-2B 推车两张 SVG 未登记；`content.json`、`s5_rules.json`、`s5_balance_v2.json` 三处冻结数据不符。未修改它们。另用原 `S5Checker` 的 `check_sources/check_document/check_profile/inspect_s3` 单独隔离导入、资源检查和 8 帧无窗口启动，387 段动画、3,419 帧通过，**不替代全检**。

从项目根执行。已有导入缓存可直接复核。需要重新导入时走工作室隔离资源导入；每次新建测试目录并确认上个 Godot 已退出。

```powershell
$env:GODOT_BIN='D:\godot\Godot_v4.7.2-stable_win64.exe'
# --check-fog 只读；有明确写入授权时用 --fog-only 按 B 稿重建，不自动修改登记
python -B -X utf8 tools/build_s6_typing_art.py --check-fog
python -B -X utf8 design/garden-guard/s6-pet-serial/T01/run_t01.py --protect-cat
python -B -X utf8 design/garden-guard/s6-pet-serial/T03/proof.py
powershell -NoProfile -File tools/check.ps1 -Godot $env:GODOT_BIN -Report "tmp/checks/S6-T03-$([guid]::NewGuid())/asset_check.json"
python -B -X utf8 design/garden-guard/validate_plan.py
```

测试均为 `--test-user`、独立 APPDATA/LOCALAPPDATA/TEMP，单实例，未读取真实键盘或存档。回退时仅取本卡变更；手册与登记按条回退，勿覆盖其他卡。下一项 **T04**：先看 [小云手左](parts/fog_hand_left.svg)、[小云手右](parts/fog_hand_right.svg)、[握鼠姿](parts/fog_grip.svg)，依照 B 稿待机 (79,134) 和 (191,134)，用两只独立悬浮手替换旧长管，检验远键、压扁、回弹、鼠标和交替快打。不要重做猫、鸡或整套脸。
