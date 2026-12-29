"""Additional workbench pages and local evidence operations."""
import difflib
import json
import os
import re
import shutil
import subprocess
import threading
import time
from itertools import islice
from queue import Empty, SimpleQueue
import tkinter as tk
import winsound
from pathlib import Path
from tkinter import filedialog, messagebox, simpledialog, ttk

from workbench_jobs import fingerprint_file, sha256, source_identity


ARCADE = {
    "接种子": "play_pea", "弹球消砖": "play_ball", "泡泡龙": "play_bubble",
    "连珠小径": "play_marble", "花园弹珠台": "play_pinball", "摇杆老虎机": "play_slots", "跑灯水果机":"play_fruit",
}
PHASES = {"准备": "prep", "战斗": "battle", "领奖": "reward", "结算": "result"}
UNLOCKS = {"按关卡进度": "progress", "全解锁": "all", "指定伙伴":"selected", "新档": "fresh"}
FIXTURES = {"新档":"fresh", "战斗中":"battle", "领奖中":"reward", "S4 领奖中":"s4_reward",
            "损坏档":"corrupt", "未来版本":"future"}
RESULTS = ("待复现", "已复现", "待复验", "已复验")


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def pretty(value):
    return json.dumps(value, ensure_ascii=False, indent=2)


def atomic_json(path, data):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(pretty(data) + "\n", encoding="utf-8")
    temporary.replace(path)


def history(work):
    for path in sorted((work / "runs").glob("*/run.json"), reverse=True):
        try:
            yield path.parent, load(path)
        except (OSError, ValueError):
            continue


def detail_panel(parent, height=12):
    frame = ttk.Frame(parent)
    frame.pack(fill="both", expand=True, pady=8)
    text = tk.Text(frame, wrap="word", height=height, padx=9, pady=7, state="disabled")
    scroll = ttk.Scrollbar(frame, orient="vertical", command=text.yview)
    text.configure(yscrollcommand=scroll.set)
    text.pack(side="left", fill="both", expand=True)
    scroll.pack(side="right", fill="y")
    return text


def show(text, value):
    text.configure(state="normal")
    text.delete("1.0", "end")
    text.insert("1.0", value if isinstance(value, str) else pretty(value))
    text.configure(state="disabled")


class Pages:
    def __init__(self, app, tabs, root, workspace, game, engine):
        self.app = app
        self.tabs = tabs
        self.root = root
        self.work = workspace
        self.game = game
        self.engine = engine
        self.home_refresh = None
        self.home_dirty = False
        self.design = root / "design/garden-guard"
        self.research = root / "research/garden-guard"
        self.art = load(game / "data/art_library.json")
        self.asset_registry = load(self.research / "catalog_garden_guard_s5.json")["files"]
        self.hd_registry = load(self.root / "tools/policy_garden_guard_s5_hd.json") if (
            self.root / "tools/policy_garden_guard_s5_hd.json"
        ).is_file() else {}
        self.home = self.page("项目")
        tabs.insert(0, self.home, text="项目")
        self.build_home()
        self.build_lab()
        self.build_catalog()
        self.build_saves()
        self.build_evidence()
        self.build_archive()
        tabs.bind("<<NotebookTabChanged>>", self.on_tab_changed, add="+")

    def on_tab_changed(self, _event):
        if self.tabs.select() == str(self.home):
            self.refresh_home()

    def page(self, title):
        page = ttk.Frame(self.tabs, padding=16)
        self.tabs.add(page, text=title)
        return page

    def row(self, parent):
        frame = ttk.Frame(parent)
        frame.pack(fill="x", pady=(0, 7))
        return frame

    def buttons(self, row, *actions):
        for label, command in actions:
            ttk.Button(row, text=label, command=self.safe(command)).pack(side="left", padx=(0, 6))

    def safe(self, action):
        def invoke():
            try:
                return action()
            except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
                self.app.status.set(f"操作失败 · {error}")
        return invoke

    def select_file(self, title, extension):
        path = filedialog.askopenfilename(parent=self.app.window, title=title,
            filetypes=[(extension.upper(), f"*{extension}"), ("所有文件", "*.*")])
        return Path(path) if path else None

    def combo(self, row, label, values, default=None, width=14):
        ttk.Label(row, text=label).pack(side="left", padx=(0, 5))
        var = tk.StringVar(value=default if default is not None else next(iter(values)))
        box = ttk.Combobox(row, textvariable=var, values=list(values), width=width, state="readonly")
        box.pack(side="left", padx=(0, 10))
        return var, box

    def entry(self, row, label, value, width):
        ttk.Label(row, text=label).pack(side="left", padx=(0, 5))
        var = tk.StringVar(value=value)
        ttk.Entry(row, textvariable=var, width=width).pack(side="left", padx=(0, 10))
        return var

    def build_home(self):
        row = self.row(self.home)
        self.buttons(row, ("刷新项目状态", self.refresh_home),
                     ("打开源码工程目录", lambda: self.app.open_path(self.game)),
                     ("导入 Godot 资源", lambda: self.app.launch_suite("import")),
                     ("素材与数据检查", lambda: self.app.launch_suite("assets")),
                     ("打开工作台数据", lambda: self.app.open_path(self.work)))
        row = self.row(self.home)
        self.buttons(row, ("新版新档试玩", lambda: self.app.launch_preview("主战场","G001",self.app.size.get(),self.app.large_text.get(),unlock="fresh")), ("按原版本重开现场", self.reopen_latest), ("重跑上次失败", self.retry_latest_failure),
                     ("备份预设和地图", self.backup_workspace), ("清理运行记录", self.clean_runs))
        row = self.row(self.home)
        self.favorite, self.favorite_box = self.combo(row, "收藏关卡", [""])
        self.buttons(row, ("打开收藏", self.open_favorite), ("打开待复验现场", self.open_pending_issue))
        self.refresh_favorites()
        self.home_text = detail_panel(self.home)
        self.refresh_home()

    def active_run(self):
        return self.app.log.parent if self.app.process is not None and self.app.log is not None else None

    def visible_run(self, folder, run):
        if run.get("state") == "运行中" and folder != self.active_run():
            return {**run, "state": "已中断"}
        return run

    def refresh_home(self):
        if self.home_refresh is not None:
            self.home_dirty = True
            return
        results = self.home_refresh = SimpleQueue()
        active = self.active_run()

        def collect():
            try:
                results.put(self._home_summary(active))
            except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
                results.put(f"读取项目状态失败 · {error}")

        def present():
            try:
                value = results.get_nowait()
            except Empty:
                self.app.window.after(80, present)
                return
            self.home_refresh = None
            show(self.home_text, value)
            if self.home_dirty:
                self.home_dirty = False
                self.refresh_home()

        threading.Thread(target=collect, daemon=True).start()
        self.app.window.after(80, present)

    def _home_summary(self, active):
        git = source_identity()
        version = re.search(r'config/version="([^"]+)"', (self.game / "project.godot").read_text("utf-8"))
        try:
            engine = self.engine()
            version_out = subprocess.check_output([engine, "--version"], encoding="utf-8", timeout=8,
                                                   creationflags=subprocess.CREATE_NO_WINDOW).strip()
        except (OSError, subprocess.SubprocessError) as error:
            engine, version_out = str(error), "请检查 GODOT_BIN"
        atmosphere = self.game / "assets/garden_guard_s7_4/atmosphere"
        missing = 0
        for src in atmosphere.glob("*.png"):
            meta = src.with_suffix(".png.import")
            target = re.search(r'(?m)^path="res://([^"]+)"', meta.read_text("utf-8") if meta.is_file() else "")
            missing += not (target and (self.game / target[1]).is_file())
        if missing:
            age = f"缺 {missing} 张主线氛围贴图缓存，请导入资源"
        else:
            age = "已有导入缓存" if (self.game / ".godot/imported").is_dir() else "需要首次导入"
        recent = []
        for folder, data in islice(history(self.work), 7):
            state = "已中断" if data.get("state") == "运行中" and folder != active else data.get("state")
            recent.append(f"{state} · {data.get('title', folder.name)}")
        return (f"当前源码 · 新版正式主线（300关）{version[1] if version else ''}\n{self.game}\n"
                f"Godot {version_out} · {age}\n{engine}\n\n"
                f"Git  {git['branch']}  {git['revision'][:12]}\n{git['changes'] or '工作区无改动'}\n\n"
                f"工作台目录\n{self.work}\n\n"
                "最近运行\n" + ("\n".join(recent) or "暂无"))

    def reopen_latest(self):
        for folder, data in history(self.work):
            if data.get("runtime", {}).get("action") in {"preview","formal_preview"}:
                self.app.repeat_run(folder, data)
                return
        self.app.status.set("暂无可以重开的场景。")

    def refresh_favorites(self):
        self.favorite_box.configure(values=self.app.favorites)
        self.favorite.set(self.app.favorites[0] if self.app.favorites else "")

    def open_favorite(self):
        level = self.favorite.get()
        if level:
            self.app.launch_preview("主战场", level, self.app.size.get(), self.app.large_text.get())
        else:
            self.app.status.set("还没有收藏关卡，可在主线列表里添加。")

    def open_pending_issue(self):
        for issue in reversed(self.issues):
            if issue["state"] == "待复验":
                pair = self.issue_run(issue)
                if pair:
                    self.app.repeat_run(*pair)
                    return
        self.app.status.set("暂无关联了运行记录的待复验问题。")

    def retry_latest_failure(self):
        for folder, data in history(self.work):
            if data.get("state") in {"失败", "超时", "已取消"}:
                self.app.repeat_run(folder, data)
                return
        self.app.status.set("暂无失败记录。")

    def backup_workspace(self):
        target = filedialog.asksaveasfilename(parent=self.app.window, defaultextension=".zip",
                                              initialfile="garden_guard_workbench.zip")
        if target:
            import zipfile
            with zipfile.ZipFile(target, "x", zipfile.ZIP_DEFLATED) as archive:
                for item in (self.work / "presets.json", self.app.overrides_path, self.work / "issues.json",
                             self.app.favorites_path):
                    if item.is_file():
                        archive.write(item, item.relative_to(self.work))
            self.app.status.set(f"备份已保存 · {target}")

    def clean_runs(self):
        if self.app.process is not None:
            self.app.status.set("请先结束当前运行。")
            return
        categories = {"截图": "*.png", "引擎日志": "*.log", "一次性测试档": "save*.json"}
        choice = simpledialog.askstring("清理运行记录", "输入要清理的类型：截图、引擎日志、一次性测试档",
                                        parent=self.app.window)
        if choice not in categories:
            return
        root = (self.work / "runs").resolve()
        paths = [path for path in root.rglob(categories[choice]) if path.is_file()
                 and path.resolve().is_relative_to(root)]
        if choice == "一次性测试档":
            paths = [path for path in paths if "profile" in path.relative_to(root).parts]
        if paths and messagebox.askyesno("清理运行记录", f"删除 {len(paths)} 个{choice}文件？", parent=self.app.window):
            for path in paths:
                path.unlink()
            self.refresh_home()

    def build_lab(self):
        page = self.page("精确复现与模拟")
        self.lab_revision, _ = self.combo(self.row(page), "运行版本", ["新版正式","历史 S7（直达与旧模拟）"], width=24)
        row = self.row(page)
        self.lab_mode, _ = self.combo(row, "窗口", ["主战场", "小院", "桌宠", "打字", *ARCADE])
        self.lab_level = self.entry(row, "关卡", "G001", 7)
        self.lab_wave = self.entry(row, "波次", "1", 4)
        self.lab_phase, _ = self.combo(row, "阶段", PHASES, width=6)
        self.lab_unlock, _ = self.combo(row, "进度", UNLOCKS, width=10)
        row = self.row(page)
        self.lab_seed = self.entry(row, "旧版随机种子", "20261119", 12)
        self.lab_size = self.entry(row, "尺寸", "默认", 11)
        self.lab_large = tk.BooleanVar()
        ttk.Checkbutton(row, text="大字号", variable=self.lab_large).pack(side="left", padx=6)
        self.lab_actor, _ = self.combo(row, "伙伴", ["默认", *self.art["life"]], width=14)
        self.lab_clip = self.entry(row, "动作 ID", "", 11)
        row = self.row(page)
        self.lab_lineup = self.entry(row, "阵容（伙伴:守位，守位从 1 开始）", "", 38)
        self.lab_notice = self.entry(row, "提示", "", 27)
        self.lab_direct = tk.BooleanVar(value=True)
        ttk.Checkbutton(row, text="波次直达", variable=self.lab_direct).pack(side="left", padx=4)
        row = self.row(page)
        self.lab_scope, _ = self.combo(row, "模拟范围", ["单关", "本章", "全主线"], width=7)
        self.lab_strategy, _ = self.combo(row, "策略", ["0", "1", "2", "3"], width=4)
        self.lab_duration = self.entry(row, "性能采样秒数", "15", 6)
        self.buttons(row, ("进入现场", self.start_scene), ("保存场景参数", self.save_scene),
                     ("载入参数", self.load_scene), ("模拟", self.simulate), ("性能采样", self.profile))
        row = self.row(page)
        self.buttons(row, ("暂停 / 继续", lambda: self.app.send_command("pause")),
                     ("单步", lambda: self.app.send_command("step")),
                     ("1×", lambda: self.app.send_command("speed", 1)),
                     ("2×", lambda: self.app.send_command("speed", 2)),
                     ("截图", lambda: self.app.send_command("capture")),
                     ("打开本次记录", self.open_active),
                     ("原生窗口专项", lambda: self.app.launch_suite("desktop")))
        row = self.row(page)
        self.performance_scene, _ = self.combo(row, "性能场景", [
            "使用当前配置", "后期四路", "密集战斗", "高清人物", "桌宠待机", "窗口反复切换",
        ], width=16)
        self.lab_unlocked = self.entry(row, "追加解锁伙伴（英文逗号分隔）", "", 29)
        row = self.row(page)
        self.lab_fruit_special = self.entry(row, "水果机大奖概率倍率", "1", 7)
        ttk.Label(row, text="涵盖超级大奖、开火车、大三元、小三元。1 为原概率，10000 每轮必出其中一种。").pack(side="left", padx=6)
        ttk.Label(page, text="尺寸例如 1600x900。小院和桌宠按宽度保持比例。截图为游戏画面，原生边框见窗口专项。").pack(anchor="w")
        self.lab_report = detail_panel(page)
        show(self.lab_report, "新版正式使用签名地图及原随机规则，从第1波真实备战开始；旧版种子、波次直达、固定守位阵容、模拟和旧性能采样须明确选择历史 S7。\n"
             "桌宠程序控制可在工作台触发。战斗继续运行时可切回游戏窗口。")

    def scene_options(self):
        mode = self.lab_mode.get()
        level = self.lab_level.get().strip().upper()
        if not (level in self.app.levels or re.fullmatch(r"[LC][0-9]{2}", level)):
            raise ValueError("请输入关卡编号，例如 G071 或 L01。")
        phase = PHASES[self.lab_phase.get()]
        wave = int(self.lab_wave.get())
        seed = int(self.lab_seed.get())
        if not 1 <= wave <= 12 or not 0 <= seed <= 0xffffffff:
            raise ValueError("波次需在 1–12，种子需在 0–4294967295。")
        opts = {"action":"preview", "revision":"legacy" if self.lab_revision.get().startswith("历史") else "signed-player", "level":level, "wave":wave, "phase":phase, "seed":seed,
                "unlock":UNLOCKS[self.lab_unlock.get()], "strategy":int(self.lab_strategy.get()),
                "mode":{"主战场":"main", "桌宠":"pet", "打字":"typing"}.get(mode, "garden"),
                "activity":ARCADE.get(mode, ""), "actor":"" if self.lab_actor.get() == "默认" else self.lab_actor.get(),
                "clip":self.lab_clip.get().strip(), "notice":self.lab_notice.get(), "capture":True,
                "large":self.lab_large.get(), "lineup":[], "direct_wave":self.lab_direct.get()}
        if opts["activity"] == "play_fruit":
            multiplier = self.lab_fruit_special.get().strip()
            if not re.fullmatch(r"[0-9]{1,5}", multiplier) or not 1 <= int(multiplier) <= 10000:
                raise ValueError("水果机大奖概率倍率需为 1–10000 的整数。")
            opts["fruit_special_multiplier"] = int(multiplier)
        if opts["unlock"] == "selected":
            opts["unlocked_actors"] = [item.strip() for item in self.lab_unlocked.get().split(",") if item.strip()]
        if self.lab_size.get() != "默认":
            extent = re.fullmatch(r"(\d{2,4})\s*[x×]\s*(\d{2,4})", self.lab_size.get())
            if not extent or int(extent[1]) < 80 or int(extent[2]) < 80:
                raise ValueError("尺寸格式例如 1600x900。")
            opts["extent"] = [int(extent[1]), int(extent[2])]
        for pair in self.lab_lineup.get().split(","):
            if pair.strip():
                actor, _, pad = pair.strip().partition(":")
                opts["lineup"].append({"actor":actor, "pad":int(pad) - 1})
        return opts

    def start_scene(self):
        self.app.launch_runtime("精确现场", self.scene_options())

    def save_scene(self):
        path = filedialog.asksaveasfilename(parent=self.app.window, defaultextension=".json",
                                            initialfile="场景预设.json")
        if path:
            atomic_json(Path(path), self.scene_options())

    def load_scene(self):
        path = self.select_file("打开场景预设", ".json")
        if path:
            options = load(path)
            if options.get("action") != "preview":
                raise ValueError("请选择工作台场景预设。")
            self.app.launch_runtime("导入场景预设", options)

    def simulate(self):
        if not self.lab_revision.get().startswith("历史"):
            raise ValueError("旧策略模拟仅供历史 S7 对照，请先明确选择历史版本。")
        opts = self.scene_options()
        level = opts["level"]
        scope = self.lab_scope.get()
        levels = [level]
        if scope == "全主线":
            levels = list(self.app.levels)
        elif scope == "本章":
            chapter = self.app.levels.get(level, {}).get("chapter")
            if chapter is None:
                raise ValueError("章节模拟需要内容目录中的主线关。")
            levels = [key for key, value in self.app.levels.items() if value["chapter"] == chapter]
        self.app.launch_runtime("战斗模拟 · " + scope, {**opts, "action":"simulate", "levels":levels})

    def profile(self):
        if not self.lab_revision.get().startswith("历史"):
            raise ValueError("此旧性能夹具仅供历史 S7 对照；新版可从正式试玩现场验证。")
        duration = int(self.lab_duration.get())
        if not 3 <= duration <= 3600:
            raise ValueError("性能采样时长需在 3–3600 秒。")
        scenario = self.performance_scene.get()
        presets = {
            "后期四路":{"level":"G091", "mode":"main", "wave":5, "phase":"battle"},
            "密集战斗":{"level":"G100", "mode":"main", "wave":5, "phase":"battle", "strategy":2},
            "高清人物":{"mode":"garden", "actor":"claude", "clip":"idle"},
            "桌宠待机":{"mode":"pet", "actor":"deepseek", "clip":"idle"},
            "窗口反复切换":{"mode":"main", "cycle_windows":True},
        }
        opts = self.scene_options()
        if scenario in presets:
            opts = {"level":"G001", "mode":"main", "phase":"prep", "wave":1, "unlock":"all",
                    "seed":20261119, "direct_wave":True, **presets[scenario]}
        self.app.launch_runtime("历史性能采样 · " + scenario, {**opts, "revision":"legacy", "action":"performance",
                                          "seconds":duration, "start_paused":False})

    def open_active(self):
        if self.app.log:
            self.app.open_path(self.app.log.parent)

    def on_complete(self, report):
        if report.is_file():
            data = load(report)
            if "fixture" in data:
                self.refresh_samples()
            target = self.save_report if "accepted" in data or "fixture" in data else self.lab_report
            show(target, data)
        self.refresh_runs()
        if self.tabs.select() == str(self.home):
            self.refresh_home()

    def build_catalog(self):
        page = self.page("内容与素材")
        row = self.row(page)
        self.catalog_kind, _ = self.combo(row, "分类", ["生活动画", "战斗动画", "特效", "贴图", "音效", "音效组合", "游戏内容"])
        self.catalog_query = self.entry(row, "名称或 ID", "", 25)
        self.buttons(row, ("游戏资源预览 / 试听", self.preview_asset), ("打开资源或数据", self.open_asset),
                     ("停止试听", lambda: winsound.PlaySound(None, 0)))
        self.buttons(self.row(page), ("商城配饰锚点 / 遮罩", self.app.launch_cosmetics))
        self.asset_list = tk.Listbox(page, height=11, exportselection=False)
        self.asset_list.pack(fill="x")
        self.asset_details = detail_panel(page)
        self.asset_rows = []
        self.asset_list.bind("<<ListboxSelect>>", lambda _event: self.show_asset())
        self.catalog_kind.trace_add("write", lambda *_: self.refresh_assets())
        self.catalog_query.trace_add("write", lambda *_: self.refresh_assets())
        self.refresh_assets()

    def refresh_assets(self):
        mapping = {"生活动画":"life", "战斗动画":"actors", "特效":"effects", "贴图":"textures"}
        kind = self.catalog_kind.get()
        candidates = []
        if kind in mapping:
            category = mapping[kind]
            candidates = [(key, category, path, {"path":path}) for key, path in self.art[category].items()]
        elif kind == "音效":
            candidates = [(Path(item["path"]).stem, "audio", item["path"], item)
                          for item in load(self.research / "audio_manifest_s5.json")]
        elif kind == "音效组合":
            by_name = {Path(item["path"]).stem: item["path"] for item in load(self.research / "audio_manifest_s5.json")}
            for label, names in {"战斗与指令":["battle_loop","click","s5_bean_burst"],
                                 "小院与互动":["care","click"], "奖励与反馈":["click","aid_pop"]}.items():
                tracks = [by_name[name] for name in names if name in by_name]
                candidates.append((label, "mix", tracks[0], {"tracks":tracks}))
        else:
            def entries(value, section):
                if isinstance(value, dict):
                    if isinstance(value.get("id"), str):
                        yield section, value
                    for key, item in value.items():
                        yield from entries(item, section + "/" + key)
                elif isinstance(value, list):
                    for item in value:
                        yield from entries(item, section)
            for filename in ("content.json", "s5_rules.json", "s4_rules.json"):
                path = self.game / "data" / filename
                for section, row in entries(load(path), filename):
                    candidates.append((row["id"], section, str(path), row))
        search = self.catalog_query.get().strip().casefold()
        self.asset_rows = [row for row in candidates if search in f"{row[0]} {row[1]} {row[3].get('name', '')}".casefold()]
        self.asset_list.delete(0, "end")
        for asset, group, _, data in self.asset_rows:
            self.asset_list.insert("end", f"{asset}    {data.get('name', group)}")
        if self.asset_rows:
            self.asset_list.selection_set(0)
        self.show_asset()

    def asset_selection(self):
        selected = self.asset_list.curselection()
        return self.asset_rows[selected[0]] if selected else None

    def show_asset(self):
        selected = self.asset_selection()
        if selected is None:
            show(self.asset_details, "没有匹配条目。")
            return
        key, category, path, data = selected
        detail = {"ID":key, "分类":category, "资源":path, "数据":data}
        if category == "life":
            detail["高清帧条"] = self.art.get("life_hd", {}).get(key, {})
            detail["高清登记"] = [item for item in self.hd_registry.get("files", []) if item.get("actor") == key]
        if path.startswith("res://"):
            detail["素材登记"] = [item for item in self.asset_registry if item.get("alias") == key or item.get("target") == path]
            uses = []
            for file in (self.game / "scripts/garden_guard").glob("*.gd"):
                if f'"{key}"' in file.read_text("utf-8-sig"):
                    uses.append(file.name)
            detail["引用脚本"] = uses
            detail["登记入口"] = [str(self.research / "catalog_garden_guard_s5.json"),
                                  str(self.root / "tools/policy_garden_guard_s5_hd.json"),
                                  str(self.design / "S5-许可与制作名单.md")]
        show(self.asset_details, detail)

    def open_asset(self):
        selected = self.asset_selection()
        if selected:
            self.app.open_path(self.asset_path(selected[2]))

    def asset_path(self, path):
        return self.game / path[6:] if path.startswith("res://") else Path(path)

    def preview_asset(self):
        selected = self.asset_selection()
        if selected is None:
            return
        key, category, path, data = selected
        if category == "audio":
            winsound.PlaySound(str(self.asset_path(path)), winsound.SND_FILENAME | winsound.SND_ASYNC)
        elif category in ("life", "actors", "effects", "textures"):
            self.app.launch_art(category, key)
        elif category == "mix":
            self.app.launch_art("audio", "|".join(data["tracks"]))
        else:
            self.open_asset()

    def build_saves(self):
        page = self.page("存档")
        self.samples = self.work / "samples"
        self.samples.mkdir(exist_ok=True, parents=True)
        row = self.row(page)
        self.buttons(row, ("导入测试副本", self.import_sample), ("打开样本目录", lambda: self.app.open_path(self.samples)),
                     ("验证迁移和重读", self.verify_sample),
                     ("通过备份验证恢复", lambda: self.verify_sample(True)), ("备份个人存档", self.backup_personal),
                     ("恢复个人存档", self.restore_personal))
        row = self.row(page)
        self.sample_kind, _ = self.combo(row, "生成测试样本", FIXTURES)
        self.buttons(row, ("生成", lambda: self.make_sample(FIXTURES[self.sample_kind.get()])))
        self.claim = tk.BooleanVar(value=True)
        ttk.Checkbutton(page, text="如果样本在领奖阶段，验证重复领奖", variable=self.claim).pack(anchor="w")
        self.sample_list = tk.Listbox(page, height=7, exportselection=False)
        self.sample_list.pack(fill="x", pady=6)
        self.sample_list.bind("<<ListboxSelect>>", lambda _event: self.show_sample())
        self.save_report = detail_panel(page)
        self.refresh_samples()

    def make_sample(self, kind):
        key = next(label for label, value in FIXTURES.items() if value == kind)
        destination = self.samples / f"{time.time_ns()}_{key}.json"
        self.app.launch_runtime("生成存档样本 · " + key, {"action":"fixture", "kind":kind, "destination":str(destination)})

    def refresh_samples(self):
        self.sample_files = sorted(self.samples.glob("*.json"))
        self.sample_list.delete(0, "end")
        for path in self.sample_files:
            self.sample_list.insert("end", path.name.partition("_")[2] or path.name)
        if self.sample_files:
            self.sample_list.selection_set(0)
        self.show_sample()

    def sample_selection(self):
        selection = self.sample_list.curselection()
        return self.sample_files[selection[0]] if selection else None

    def show_sample(self):
        path = self.sample_selection()
        if path is None:
            show(self.save_report, "导入任意版本的存档副本或损坏档作为测试样本。")
            return
        try:
            state = load(path)
            overview = {key:state.get(key) for key in ("schema_version", "content_version", "mode")}
            battle = state.get("battle", {})
            overview["battle"] = {key:battle.get(key) for key in ("level", "phase", "wave", "food")}
        except (ValueError, TypeError, AttributeError):
            overview = {"状态":"这份样本无法解析为正常的 JSON 存档。"}
        show(self.save_report, {**fingerprint_file(path), **overview})

    def import_sample(self):
        source = self.select_file("选择存档样本", ".json")
        if source:
            target = self.samples / f"{time.time_ns()}_{source.name}"
            shutil.copyfile(source, target)
            if sha256(source) != sha256(target):
                raise OSError("副本校验失败。")
            self.refresh_samples()
            self.sample_list.selection_clear(0, "end")
            self.sample_list.selection_set(self.sample_files.index(target))
            self.show_sample()

    def verify_sample(self, recovery=False):
        path = self.sample_selection()
        if path:
            options = {"action":"save", "sample":str(path), "sha256":sha256(path), "claim":self.claim.get()}
            if recovery:
                backup = self.select_file("选择恢复用备份", ".json")
                if not backup:
                    return
                target = self.samples / f"{time.time_ns()}_{backup.name}"
                shutil.copyfile(backup, target)
                if sha256(backup) != sha256(target):
                    raise OSError("备份副本校验失败。")
                options.update(backup=str(target), backup_sha256=sha256(target))
            self.app.launch_runtime("隔离存档验证", options)

    def personal_path(self):
        return Path(os.environ["APPDATA"]) / "GardenGuardS1/garden_guard/save.json"

    def backup_personal(self):
        src = self.personal_path()
        if not src.is_file():
            raise OSError(f"找不到个人存档 {src}")
        target = filedialog.asksaveasfilename(parent=self.app.window, defaultextension=".json",
                                              initialfile="GardenGuard-personal-backup.json")
        if target:
            if Path(target).exists():
                raise OSError("请选择新的备份文件名。")
            expected = sha256(src)
            shutil.copyfile(src, target)
            if sha256(Path(target)) != expected:
                raise OSError("复制期间存档发生变化，请退出游戏后重试。")
            self.app.status.set(f"个人存档备份已保存 · {sha256(Path(target))[:12]}")

    def restore_personal(self):
        source = self.select_file("选择已验证的存档备份", ".json")
        if not source:
            return
        past = [load(folder / "report.json") for folder, run in history(self.work)
                if run.get("runtime", {}).get("action") == "save"
                and not run["runtime"].get("claim") and run.get("state") == "通过"
                and not run["runtime"].get("backup")
                and run["runtime"].get("sha256") == sha256(source) and (folder / "report.json").is_file()]
        if not any(report.get("roundtrip") for report in past):
            raise ValueError("请先导入此文件并运行一次迁移和重读验证，此次验证需使用原始领奖状态。")
        destination = self.personal_path()
        if self.app.process is not None:
            raise ValueError("请先关闭工作台运行中的任务。")
        active = subprocess.run(["tasklist.exe", "/FO", "CSV", "/NH"], capture_output=True,
                                creationflags=subprocess.CREATE_NO_WINDOW, check=True)
        if b"godot" in active.stdout.lower() or b"gardenguard" in active.stdout.lower():
            raise ValueError("检测到 Godot 或 GardenGuard 进程，请先关闭游戏和编辑器。")
        destination.parent.mkdir(parents=True, exist_ok=True)
        backup = destination.with_name(f"save.before_workbench_{time.time_ns()}.json")
        if not messagebox.askyesno("恢复个人存档", f"恢复到\n{destination}\n\n已有文件将备份到\n{backup}",
                                   parent=self.app.window):
            return
        if destination.exists():
            shutil.copyfile(destination, backup)
        temporary = destination.with_name(backup.stem + ".tmp")
        shutil.copyfile(source, temporary)
        if sha256(temporary) != sha256(source):
            raise OSError("恢复副本校验失败。")
        temporary.replace(destination)
        self.app.status.set(f"存档已恢复 · {destination}")

    def build_evidence(self):
        page = self.page("证据与反馈")
        row = self.row(page)
        self.buttons(row, ("刷新", self.refresh_runs), ("运行目录", self.open_selected_run),
                     ("按原条件重跑", self.repeat_selected), ("重跑组内失败项", self.repeat_failed_cases),
                     ("比较上次结果", self.compare_runs), ("比较截图", self.compare_screens),
                     ("导出报告", self.export_evidence))
        self.run_list = tk.Listbox(page, height=7, exportselection=False)
        self.run_list.pack(fill="x")
        self.run_list.bind("<<ListboxSelect>>", lambda _event: self.show_run())
        row = self.row(page)
        self.issue_title = self.entry(row, "反馈标题", "", 22)
        self.issue_state, _ = self.combo(row, "状态", RESULTS, width=7)
        self.buttons(row, ("记录选中运行", self.add_issue), ("打开反馈", self.open_issue),
                     ("更新状态", self.update_issue), ("复制复现信息", self.copy_issue))
        self.issue_notes = self.entry(self.row(page), "操作步骤 / 设备 / 复验结果", "", 69)
        row = self.row(page)
        self.manual_case, _ = self.combo(row, "人工验收", [
            "多显示器 / 混合 DPI", "显示器拔除", "睡眠唤醒", "老板键与焦点", "透明边缘与点击穿透",
        ], width=20)
        self.buttons(row, ("填入验收项", self.manual_template))
        self.issue_box = ttk.Combobox(page, state="readonly")
        self.issue_box.pack(fill="x")
        self.issue_box.bind("<<ComboboxSelected>>", lambda _event: self.show_issue())
        self.evidence = detail_panel(page, 8)
        self.issue_path = self.work / "issues.json"
        self.issues = load(self.issue_path) if self.issue_path.is_file() else []
        self.refresh_issues()
        self.refresh_runs()

    def manual_template(self):
        self.issue_title.set(self.manual_case.get())
        self.issue_notes.set("设备/显示器：　DPI/分辨率：　操作：　实际结果：")

    def refresh_runs(self):
        selected = self.run_selection() if hasattr(self, "runs") else None
        self.runs = [(folder, self.visible_run(folder, data))
                     for folder, data in islice(history(self.work), 100)]
        self.run_list.delete(0, "end")
        for folder, data in self.runs:
            self.run_list.insert("end", f"{data.get('started', '')}    {data.get('state', '')}    {data.get('title', folder.name)}")
        if self.runs:
            index = next((index for index, entry in enumerate(self.runs)
                          if selected and entry[0] == selected[0]), 0)
            self.run_list.selection_set(index)
            self.show_run()

    def run_selection(self):
        items = self.run_list.curselection()
        return self.runs[items[0]] if items else None

    def run_data(self, folder):
        check = load(folder / "run.json").get("check")
        extra = {"asset":"asset_check.json", "startup":"s5_startup_checks.json"}.get(check, f"{check}.json")
        for filename in ("report.json", "suite.json", extra):
            if (folder / filename).is_file():
                try:
                    return load(folder / filename)
                except (OSError, ValueError):
                    return {"状态":"报告未完整写入", "文件":filename}
        return {}

    def show_run(self):
        pair = self.run_selection()
        if pair:
            folder, run = pair
            show(self.evidence, {**run, "目录":str(folder), "结果":self.run_data(folder)})

    def open_selected_run(self):
        pair = self.run_selection()
        if pair:
            self.app.open_path(pair[0])

    def repeat_selected(self):
        pair = self.run_selection()
        if pair:
            self.app.repeat_run(*pair)

    def repeat_failed_cases(self):
        pair = self.run_selection()
        if pair:
            failed = [item["case"] for item in self.run_data(pair[0]).get("cases", [])
                      if item.get("state") in {"失败", "超时"}]
            if failed:
                self.app.launch_suite(",".join(failed))
            else:
                self.app.status.set("这条运行没有可单独重跑的失败项。")

    def compare_runs(self):
        selected = self.run_selection()
        if selected is None:
            return
        folder, run = selected
        kind = run.get("runtime", {}).get("action") or run.get("suite") or run.get("check")
        for previous, old in self.runs:
            if previous.name >= folder.name:
                continue
            if kind != (old.get("runtime", {}).get("action") or old.get("suite") or old.get("check")):
                continue
            current = self.run_data(folder)
            baseline = self.run_data(previous)
            lines = difflib.unified_diff(pretty(baseline).splitlines(), pretty(current).splitlines(),
                                         fromfile=previous.name, tofile=folder.name, lineterm="")
            same = run.get("runtime") == old.get("runtime") and run.get("map_sha256") == old.get("map_sha256")
            prefix = "运行参数与地图指纹相同" if same else "运行参数或地图指纹有变化，请核对报告"
            if run.get("source") != old.get("source"):
                prefix += "。源码状态有变化"
            show(self.evidence, prefix + "\n" + ("\n".join(lines) or "结果一致。"))
            return
        self.app.status.set("暂无同类历史结果。")

    def compare_screens(self):
        first = self.select_file("选择截图基准", ".png")
        if not first:
            return
        second = self.select_file("选择当前截图", ".png")
        if not second:
            return
        try:
            from PIL import Image, ImageChops
        except ImportError as error:
            raise ValueError("截图差异需要 Pillow，可用 python -m pip install Pillow 安装。") from error
        with Image.open(first) as expected, Image.open(second) as actual:
            if expected.size != actual.size:
                raise ValueError(f"截图尺寸不同 · {expected.size} / {actual.size}")
            rgba_expected, rgba_actual = expected.convert("RGBA"), actual.convert("RGBA")
            color = ImageChops.difference(rgba_expected.convert("RGB"), rgba_actual.convert("RGB"))
            alpha = ImageChops.difference(rgba_expected.getchannel("A"), rgba_actual.getchannel("A"))
            diff = ImageChops.lighter(color, Image.merge("RGB", (alpha, Image.new("L", alpha.size), alpha)))
        destination = self.work / f"screenshot_diff_{time.time_ns()}.png"
        diff.save(destination)
        show(self.evidence, {"基准":str(first), "当前":str(second), "差异范围":diff.getbbox(),
                             "差异文件":str(destination)})
        self.app.open_path(destination)

    def export_evidence(self):
        pair = self.run_selection()
        if pair is None:
            return
        path = filedialog.asksaveasfilename(parent=self.app.window, defaultextension=".json",
                                            initialfile="workbench-evidence.json",
                                            filetypes=[("JSON 报告", "*.json"), ("证据归档", "*.zip")])
        if path:
            folder, run = pair
            files = [file for file in folder.rglob("*")
                     if file.is_file() and "profile" not in file.relative_to(folder).parts]
            data = {"run":run, "results":self.run_data(folder),
                    "files":[str(file.relative_to(folder)) for file in files]}
            if Path(path).suffix.lower() == ".zip":
                import zipfile
                with zipfile.ZipFile(path, "x", zipfile.ZIP_DEFLATED) as archive:
                    archive.writestr("evidence.json", pretty(data))
                    for file in files:
                        archive.write(file, str(file.relative_to(folder)))
            else:
                atomic_json(Path(path), data)

    def refresh_issues(self):
        self.issue_box.configure(values=[f"{item['state']} · {item['title']}" for item in self.issues])
        if self.issues:
            self.issue_box.current(len(self.issues) - 1)

    def add_issue(self):
        title = self.issue_title.get().strip()
        if not title:
            raise ValueError("请输入反馈标题。")
        pair = self.run_selection()
        self.issues.append({"title":title, "state":self.issue_state.get(), "notes":self.issue_notes.get(),
                            "run":pair[0].name if pair else "", "updated":time.strftime("%Y-%m-%d %H:%M:%S")})
        atomic_json(self.issue_path, self.issues)
        self.refresh_issues()

    def selected_issue(self):
        index = self.issue_box.current()
        return self.issues[index] if index >= 0 else None

    def show_issue(self):
        issue = self.selected_issue()
        if issue:
            self.issue_state.set(issue["state"])
            self.issue_notes.set(issue["notes"])
            show(self.evidence, issue)

    def issue_run(self, issue):
        return next(((folder, run) for folder, run in history(self.work) if folder.name == issue["run"]), None)

    def open_issue(self):
        issue = self.selected_issue()
        if issue:
            pair = self.issue_run(issue)
            if pair:
                self.app.repeat_run(*pair)
            else:
                show(self.evidence, issue)

    def update_issue(self):
        issue = self.selected_issue()
        if issue:
            issue.update(state=self.issue_state.get(), notes=self.issue_notes.get(),
                         updated=time.strftime("%Y-%m-%d %H:%M:%S"))
            current = self.issue_box.current()
            atomic_json(self.issue_path, self.issues)
            self.refresh_issues()
            self.issue_box.current(current)

    def copy_issue(self):
        issue = self.selected_issue()
        if issue:
            pair = self.issue_run(issue)
            data = {"feedback":issue}
            if pair:
                data["run"] = pair[1]
                data["evidence"] = str(pair[0])
            self.app.window.clipboard_clear()
            self.app.window.clipboard_append(pretty(data))
            self.app.status.set("复现信息已复制。")

    def build_archive(self):
        page = self.page("发布归档")
        row = self.row(page)
        self.buttons(row, ("运行源码发布前检查", lambda: self.app.launch_suite("release_preflight")),
                     ("打开选中记录", self.open_archive), ("核验已有包", self.verify_archive),
                     ("隔离运行已有 EXE", self.launch_archive))
        self.archive_list = tk.Listbox(page, height=13, exportselection=False)
        self.archive_list.pack(fill="x")
        self.archive_path = (
            sorted((self.root / "builds").glob("*.zip"))
            + sorted((self.root / "builds").glob("*/GardenGuard.exe"))
            + sorted((self.design / "validation").glob("*release*"))
            + sorted((self.design / "validation").glob("*archive*"))
            + sorted(self.design.glob("*交付报告.md"))
        )
        for path in self.archive_path:
            self.archive_list.insert("end", path.name)
        self.archive_list.bind("<<ListboxSelect>>", lambda _event: self.show_archive())
        self.archive_details = detail_panel(page)
        show(self.archive_details, "发布前检查运行当前源码和既有回归。此处可浏览历史验收记录与本机已有包。")

    def selected_archive(self):
        selected = self.archive_list.curselection()
        return self.archive_path[selected[0]] if selected else None

    def show_archive(self):
        path = self.selected_archive()
        if path and path.suffix == ".json":
            show(self.archive_details, load(path))
        elif path:
            show(self.archive_details, str(path))

    def open_archive(self):
        path = self.selected_archive()
        if path:
            self.app.open_path(path.parent if path.suffix.lower() == ".exe" else path)

    def launch_archive(self):
        path = self.selected_archive()
        if not path or path.suffix.lower() != ".exe":
            path = self.select_file("选择已解压的 GardenGuard.exe", ".exe")
        if path:
            self.app.launch_archive(path)

    def verify_archive(self):
        import zipfile
        path = self.selected_archive()
        if not path or path.suffix.lower() != ".zip":
            path = self.select_file("选择已有发布 ZIP", ".zip")
        if path:
            result = fingerprint_file(path)
            with zipfile.ZipFile(path) as archive:
                broken = archive.testzip()
                result.update(CRC="通过" if broken is None else broken, files=len(archive.namelist()))
            receipts = [entry for entry in self.archive_path if entry.suffix == ".json"
                        and result["sha256"] in entry.read_text("utf-8")]
            result["匹配的收据"] = [str(entry) for entry in receipts]
            show(self.archive_details, result)
