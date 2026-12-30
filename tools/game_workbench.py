"""Local Windows workbench for the Garden Guard source project."""

import json
import os
import difflib
import platform
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from queue import Empty, SimpleQueue
import tkinter as tk
from contextlib import ExitStack
from pathlib import Path
from tkinter import filedialog, messagebox, simpledialog, ttk

from check_assets import engine_errors
from campaign_s7 import catalog_entries
from play_campaign_s7 import game_slot, isolated_trial_environment, trial_command
from run_s5_runtime import DEFAULT_GODOT, ROOT
from workbench_jobs import process_memory, sha256, source_identity
from workbench_pages import Pages, atomic_json
from workbench_trials import CampaignTrials
import workbench_formal as Formal
from play_level import idle as formal_idle


TOOLS = ROOT / "tools"
GAME = ROOT / "game"
WORK = ROOT / "tmp/workbench"
PROFILE = WORK / "profile"
PRESETS_FILE = WORK / "presets.json"
WORLD = GAME / "data/campaign_s7/world.json"
OVERRIDES = PROFILE / "appdata/GardenGuardS1/garden_guard_campaign/maps.json"
MODES = ("主战场", "小院", "桌宠", "打字")
SIZES = ("跟随屏幕", "1600×900", "1280×720", "1440×900", "1920×1080")
MAX_STARTING_COINS = 1_000_000_000
PRESETS = {
    "主战场 · G001": (MODES[0], "G001", SIZES[0], False),
    "主战场 · G071 · 大字号": (MODES[0], "G071", "1280×720", True),
    "小院 · 960×600": (MODES[1], "G001", SIZES[0], False),
    "桌宠 · 320×384": (MODES[2], "G001", SIZES[0], False),
}
CHECKS = {
    "素材与 Godot 启动": "asset",
    "S7 主线与兼容": "s7_campaign_core_test",
    "S5 百关历史基线": "s5_campaign100_test",
    "存档兼容": "s5_compatibility_test",
    "原生窗口与大字号": "s5_app_test",
    "Windows 启动恢复": "startup",
}
GROUPS = {"quick":"快速检查", "full":"S5 完整回归", "maps":"地图专项", "desktop":"窗口与小游戏",
          "combat":"战斗专项", "legacy":"迁移与旧版", "release_preflight":"源码发布前检查",
          "import":"导入 Godot 资源", "assets":"素材与数据检查"}
GOALS = {**Formal.GOALS, "survive":"守住仓库"}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path, value):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(
        json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    temporary.replace(path)


def parse_starting_coins(value):
    value = value.strip()
    if not value:
        return None
    if value.isdecimal() and len(value) <= len(str(MAX_STARTING_COINS)):
        coins = int(value)
        if coins <= MAX_STARTING_COINS:
            return coins
    raise ValueError(f"启动金币请输入 0–{MAX_STARTING_COINS:,} 之间的整数，或留空。")


def previewable_level(level, level_id):
    def valid_cell(cell):
        return (
            isinstance(cell, list) and len(cell) == 2
            and all(isinstance(value, int) and 0 <= value <= limit for value, limit in zip(cell, (14, 7)))
        )

    try:
        recipe = level["recipe"]
        paths = recipe["variants"][0]["paths"]
        return (
            level["id"] == level_id and isinstance(level["name"], str)
            and level["goal"] in GOALS and isinstance(level["waves"], list)
            and bool(level["waves"]) and isinstance(level["chapter"], int)
            and isinstance(level["enabled_terrain"], list)
            and (2 if level["goal"] == "dual" else 1) <= len(paths) <= 4
            and all(len(path) >= 2 and all(map(valid_cell, path)) for path in paths)
            and all(map(valid_cell, recipe["pad_cells"]))
            and all(map(valid_cell, recipe.get("wetland_cells", [])))
            and isinstance(recipe.get("highground_pad", -1), int)
            and all(isinstance(item, dict) and "enemy" in item and "lane" in item
                    for item in level["waves"][0]["spawns"])
        )
    except (KeyError, IndexError, TypeError):
        return False


def find_godot():
    configured = os.environ.get("GODOT_BIN")
    candidates = [configured] if configured else [DEFAULT_GODOT, "godot_console", "godot"]
    for candidate in candidates:
        executable = shutil.which(candidate)
        if executable:
            return str(Path(executable).resolve())
    raise OSError("找不到 Godot。请把 GODOT_BIN 设为 Godot 控制台可执行文件的路径。")


def runtime_campaign():
    with tempfile.TemporaryDirectory(prefix="garden_guard_catalog_") as temporary:
        report, request = (Path(temporary) / name for name in ("catalog.json", "request.json"))
        write_json(request, {"action": "catalog"})
        godot = find_godot()
        command = [godot, "--headless", "--accessibility", "disabled", "--path", str(GAME),
                   "--script", str(TOOLS / "workbench_runtime.gd"), "--",
                   str(report), str(request), "--test-user", "--legacy-test"]
        env = os.environ.copy()
        for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
            folder = Path(temporary) / key.lower()
            folder.mkdir()
            env[key] = str(folder)
        with game_slot(godot):
            result = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace",
                                    creationflags=subprocess.CREATE_NO_WINDOW, timeout=30, env=env)
        fatal, _ = engine_errors(result.stdout + result.stderr)
        if result.returncode or fatal:
            raise OSError("Godot 无法读取当前关卡队列")
        result = read_json(report)
        return {level_id: result["levels"][level_id] for level_id in result["ids"]}, result.get("growth", {})


def check_command(check, godot):
    if check == "asset":
        return [
            "powershell.exe", "-NoProfile", "-File", str(TOOLS / "check.ps1"),
            "-RequireGame", "-Godot", godot, "-Python", sys.executable,
        ]
    if check == "startup":
        return [sys.executable, "-X", "utf8", str(TOOLS / "run_s5_startup_checks.py")]
    if check == "s5_app_test":
        # This existing view test uses native windows and the app's preview mode.
        return [
            sys.executable, "-X", "utf8", "-c",
            "from run_s5_runtime import run; "
            "run('s5_app_test', visible=True, extra=['--preview'], timeout=180)",
        ]
    if check == "s7_campaign_core_test":
        return [
            sys.executable, "-X", "utf8", "-c",
            "from run_s5_runtime import run; run('s7_campaign_core_test', extra=['--test-user'])",
        ]
    return [sys.executable, "-X", "utf8", str(TOOLS / "run_s5_runtime.py"), check]


class Workbench:
    def __init__(self, window):
        self.window = window
        self.window.title("守住萝卜田 · 游戏工作台")
        self.window.geometry("1170x760")
        self.window.minsize(1060, 640)
        self.window.protocol("WM_DELETE_WINDOW", self.close)
        self.window.option_add("*Font", ("Microsoft YaHei UI", 10))
        ttk.Style().configure("Title.TLabel", font=("Microsoft YaHei UI", 19, "bold"))
        ttk.Style().configure("TButton", padding=(12, 7))
        self.process = None
        self.process_slot = ExitStack()
        self.log = None
        self.display_suite = False
        self.catalog_loading = False
        self.overrides_path = OVERRIDES
        self.favorites_path = WORK / "favorites.json"
        self.favorites = read_json(self.favorites_path) if self.favorites_path.is_file() else []
        self.catalog_paths = {}
        self.builtin_origin = ""
        self.levels = {}
        self.growth_items = {}
        self.overrides = {}
        self.custom = read_json(PRESETS_FILE) if PRESETS_FILE.exists() else {}

        body = ttk.Frame(window, padding=18)
        body.pack(fill="both", expand=True)
        ttk.Label(body, text="游戏工作台", style="Title.TLabel").pack(anchor="w")
        tabs = ttk.Notebook(body)
        tabs.pack(fill="both", expand=True, pady=(12, 10))
        self.build_scenes(tabs)
        self.build_checks(tabs)
        self.build_campaign(tabs)
        footer = ttk.Frame(body)
        footer.pack(fill="x")
        self.status = tk.StringVar(value="就绪 · 当前源码 game/ · 工作台独立数据目录")
        ttk.Label(footer, textvariable=self.status).pack(side="left", fill="x", expand=True)
        ttk.Button(footer, text="打开运行记录", command=lambda: self.open_path(WORK / "runs")).pack(side="right")
        self.reload_campaign()
        self.trials = CampaignTrials(self, tabs, WORK)
        self.pages = Pages(self, tabs, ROOT, WORK, GAME, find_godot)
        tabs.select(self.pages.home)

    def build_scenes(self, tabs):
        page = ttk.Frame(tabs, padding=22)
        tabs.add(page, text="场景复现")
        self.mode = tk.StringVar(value=MODES[0])
        self.level = tk.StringVar(value="G001")
        self.size = tk.StringVar(value=SIZES[0])
        self.large_text = tk.BooleanVar()
        self.starting_coins = tk.StringVar()
        self.preset = tk.StringVar(value=next(iter(PRESETS)))
        fields = (
            ("预设", self.preset, tuple(PRESETS) + tuple(self.custom)),
            ("场景", self.mode, MODES),
            ("关卡", self.level, ()),
            ("主战场尺寸", self.size, SIZES),
        )
        widgets = []
        for row, (label, variable, values) in enumerate(fields):
            ttk.Label(page, text=label).grid(row=row, column=0, sticky="w", padx=(0, 16), pady=8)
            combo = ttk.Combobox(page, textvariable=variable, values=values, width=30, state="readonly")
            combo.grid(row=row, column=1, sticky="ew", pady=8)
            widgets.append(combo)
        self.preset_pick, mode_pick, self.level_pick, self.size_pick = widgets
        self.preset_pick.bind("<<ComboboxSelected>>", self.apply_preset)
        mode_pick.bind("<<ComboboxSelected>>", self.update_scene_fields)
        tools = ttk.Frame(page)
        tools.grid(row=0, column=2, padx=10)
        ttk.Button(tools, text="保存预设", command=self.save_preset).pack(side="left")
        ttk.Button(tools, text="删除预设", command=self.delete_preset).pack(side="left", padx=6)
        ttk.Checkbutton(page, text="大字号", variable=self.large_text).grid(row=4, column=1, sticky="w", pady=8)
        ttk.Label(page, text="启动金币").grid(row=5, column=0, sticky="w", pady=8)
        ttk.Entry(page, textvariable=self.starting_coins, width=16).grid(row=5, column=1, sticky="w")
        ttk.Label(page, text="留空使用默认余额，仅对本次测试生效。").grid(row=5, column=2, sticky="w", padx=10)
        ttk.Button(page, text="启动场景", command=self.launch_scene).grid(row=6, column=1, sticky="w", pady=(12, 6))
        self.scene_hint = tk.StringVar()
        ttk.Label(page, textvariable=self.scene_hint).grid(row=7, column=1, columnspan=2, sticky="w", pady=6)
        self.update_scene_fields()

    def build_checks(self, tabs):
        page = ttk.Frame(tabs, padding=22)
        tabs.add(page, text="检查与日志")
        self.check = tk.StringVar(value=next(iter(CHECKS)))
        actions = ttk.Frame(page)
        actions.pack(fill="x", pady=(0, 10))
        ttk.Combobox(actions, textvariable=self.check, values=tuple(CHECKS), state="readonly", width=23).pack(side="left")
        ttk.Button(actions, text="运行检查", command=self.run_check).pack(side="left", padx=8)
        ttk.Button(actions, text="打开日志", command=self.open_check_log).pack(side="left")
        ttk.Button(actions, text="取消当前任务", command=self.cancel_run).pack(side="left", padx=8)
        groups = ttk.Frame(page)
        groups.pack(fill="x", pady=(0, 10))
        for label, group in [("快速检查", "quick"), ("S5 完整回归", "full"), ("地图", "maps"),
                             ("窗口与小游戏", "desktop"), ("战斗", "combat"), ("迁移与旧版", "legacy")]:
            ttk.Button(groups, text=label, command=lambda name=group: self.launch_suite(name)).pack(side="left", padx=(0, 6))
        self.check_info = tk.StringVar(value="选择检查后即可运行。窗口检查会打开真实游戏窗口。")
        ttk.Label(page, textvariable=self.check_info).pack(anchor="w", pady=(0, 10))
        viewer = ttk.Frame(page)
        viewer.pack(fill="both", expand=True)
        self.output = tk.Text(viewer, wrap="word", relief="flat", padx=12, pady=9, state="disabled")
        scroll = ttk.Scrollbar(viewer, orient="vertical", command=self.output.yview)
        self.output.configure(yscrollcommand=scroll.set)
        scroll.pack(side="right", fill="y")
        self.output.pack(side="left", fill="both", expand=True)
        self.check.trace_add("write", self.select_individual_check)
        self.show_check()

    def build_campaign(self, tabs):
        page = ttk.Frame(tabs, padding=18)
        tabs.add(page, text="主线")
        left = ttk.Frame(page)
        left.pack(side="left", fill="y")
        ttk.Label(left, text="搜索关卡编号或名称").pack(anchor="w", pady=(0, 5))
        self.search = tk.StringVar()
        ttk.Entry(left, textvariable=self.search, width=27).pack(fill="x", pady=(0, 8))
        listing = ttk.Frame(left)
        listing.pack(fill="both", expand=True)
        self.level_list = tk.Listbox(listing, width=27, exportselection=False, activestyle="none")
        scroll = ttk.Scrollbar(listing, orient="vertical", command=self.level_list.yview)
        self.level_list.configure(yscrollcommand=scroll.set)
        scroll.pack(side="right", fill="y")
        self.level_list.pack(side="left", fill="both", expand=True)
        self.level_list.bind("<<ListboxSelect>>", self.show_level)
        self.search.trace_add("write", lambda *_: self.filter_levels())
        self.filters = []
        for label, values in [
            ("章节", ["全部"]),
            ("路数", ["全部", "1", "2", "3", "4"]),
            ("目标", ["全部", *GOALS.values()]),
            ("地形", ["全部", "高台", "湿地", "沃土"]),
        ]:
            group = ttk.Frame(left)
            group.pack(fill="x", pady=(5, 0))
            ttk.Label(group, text=label, width=5).pack(side="left")
            value = tk.StringVar(value="全部")
            combo = ttk.Combobox(group, values=values, textvariable=value, width=18, state="readonly")
            combo.pack(side="left")
            if label == "章节":
                self.chapter_filter = combo
            value.trace_add("write", lambda *_: self.filter_levels())
            self.filters.append(value)
        right = ttk.Frame(page, padding=(18, 0, 0, 0))
        right.pack(side="left", fill="both", expand=True)
        self.level_title = ttk.Label(right, style="Title.TLabel")
        self.level_title.pack(anchor="w")
        self.level_info = ttk.Label(right)
        self.level_info.pack(anchor="w", pady=(4, 10))
        self.map = tk.Canvas(right, background="#e9efd8", highlightthickness=0)
        self.map.pack(fill="both", expand=True)
        self.map.bind("<Configure>", lambda _: self.draw_map())
        layers = ttk.Frame(right)
        layers.pack(fill="x", pady=(6, 0))
        self.layers = {}
        for label in ("入口/出口", "守位", "地形", "首批来敌"):
            var = tk.BooleanVar(value=label != "首批来敌")
            self.layers[label] = var
            ttk.Checkbutton(layers, text=label, variable=var, command=self.draw_map).pack(side="left", padx=(0, 5))
        actions = ttk.Frame(right)
        actions.pack(fill="x", pady=(10, 0))
        self.level_actions = [
            ttk.Button(actions, text="新版试玩", command=lambda: self.launch_level(False)),
            ttk.Button(actions, text="旧版编辑器", command=lambda: self.launch_level(True)),
            ttk.Button(actions, text="旧草稿差异", command=self.show_map_diff),
            ttk.Button(actions, text="旧草稿导出", command=self.export_map),
        ]
        for button in self.level_actions:
            button.pack(side="left", padx=(0, 8))
        ttk.Button(actions, text="刷新关卡", command=self.reload_campaign).pack(side="right")
        ttk.Button(actions, text="新版目录校验", command=self.validate_formal_catalog).pack(side="right", padx=5)
        ttk.Button(actions, text="收藏 / 取消", command=self.toggle_favorite).pack(side="right")

    def update_scene_fields(self, _event=None):
        main = self.mode.get() == "主战场"
        for field in (self.level_pick, self.size_pick):
            field.configure(state="readonly" if main else "disabled")
        self.scene_hint.set({
            "主战场": "尺寸超出屏幕可用区域时，游戏会自动收缩。",
            "小院": "初始尺寸随当前屏幕可用区域。",
            "桌宠": "初始尺寸随当前屏幕；菜单同步。",
            "打字": "初始尺寸随当前屏幕；机械键盘音效。",
        }[self.mode.get()])

    def apply_preset(self, _event=None):
        mode, level, size, large_text, *coins = {**PRESETS, **self.custom}[self.preset.get()]
        for variable, value in zip((self.mode, self.level, self.size, self.large_text), (mode, level, size, large_text)):
            variable.set(value)
        self.starting_coins.set(str(coins[0]) if coins and coins[0] is not None else "")
        self.update_scene_fields()

    def save_preset(self):
        try:
            coins = parse_starting_coins(self.starting_coins.get())
        except ValueError as error:
            self.status.set(str(error))
            return
        name = simpledialog.askstring("保存场景预设", "预设名称", parent=self.window)
        if not name or not name.strip():
            return
        name = name.strip()
        if name in PRESETS:
            messagebox.showinfo("场景预设", "请给自定义预设另取一个名称。", parent=self.window)
            return
        if name in self.custom and not messagebox.askyesno("场景预设", f"覆盖「{name}」？", parent=self.window):
            return
        values = (self.mode.get(), self.level.get(), self.size.get(), self.large_text.get(), coins)
        self.update_presets({**self.custom, name: values}, name)

    def delete_preset(self):
        name = self.preset.get()
        if name not in self.custom:
            self.status.set("请选择一个自定义预设。")
            return
        remaining = {key: value for key, value in self.custom.items() if key != name}
        if self.update_presets(remaining, next(iter(PRESETS))):
            self.apply_preset()
            self.status.set("自定义预设已删除。")

    def update_presets(self, custom, selected):
        try:
            write_json(PRESETS_FILE, custom)
        except OSError as error:
            self.status.set(f"保存预设失败 · {error}")
            return False
        self.custom = custom
        self.preset_pick.configure(values=tuple(PRESETS) + tuple(custom))
        self.preset.set(selected)
        self.status.set("场景预设已保存。")
        return True

    def reload_campaign(self):
        if self.catalog_loading or self.process is not None:
            self.status.set("当前有任务在运行，暂不能刷新关卡。")
            return
        self.catalog_loading = True
        self.status.set("正在读取关卡目录，工作台仍可浏览…")
        results = SimpleQueue()

        def load_catalog():
            try:
                levels, catalog_paths = Formal.catalog(GAME)
                growth, origin = {}, Formal.LABEL
                # Historic draft files belong to S7 geometry. Never merge into
                # the signed current catalog or use them to launch the player.
                overrides = {}
                results.put((catalog_paths, levels, growth, origin, overrides))
            except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as error:
                results.put(error)

        def finish_catalog():
            try:
                result = results.get_nowait()
            except Empty:
                self.window.after(80, finish_catalog)
                return
            self.catalog_loading = False
            if isinstance(result, Exception):
                self.status.set(f"读取主线目录失败 · {result}")
                return
            self.catalog_paths, self.levels, self.growth_items, self.builtin_origin, self.overrides = result
            self._apply_catalog()
            self.status.set(f"就绪 · {len(self.levels)} 个关卡 · {self.builtin_origin}")

        threading.Thread(target=load_catalog, daemon=True).start()
        self.window.after(80, finish_catalog)

    def _apply_catalog(self):
        self.level_pick.configure(values=tuple(self.levels))
        chapters = sorted({level["chapter"] for level in self.levels.values()})
        self.chapter_filter.configure(values=("全部", *map(str, chapters)))
        if self.filters[0].get() not in self.chapter_filter["values"]:
            self.filters[0].set("全部")
        self.filter_levels()

    def filter_levels(self):
        previous = self.selected_level()
        query = self.search.get().strip().casefold()
        self.visible_levels = []
        self.level_list.delete(0, "end")
        for level_id, builtin in self.levels.items():
            level = self.overrides.get(level_id, builtin)
            name = level["name"]
            paths = level["recipe"]["variants"][0]["paths"]
            chapter, lanes, goal, terrain = [value.get() for value in self.filters]
            terrain_id = {"高台":"highground", "湿地":"wetland", "沃土":"fertile"}.get(terrain)
            if (
                query in f"{level_id} {name}".casefold()
                and chapter in ("全部", str(level["chapter"]))
                and lanes in ("全部", str(len(paths)))
                and goal in ("全部", GOALS[level["goal"]])
                and (terrain_id is None or terrain_id in level["enabled_terrain"])
            ):
                self.visible_levels.append(level_id)
                self.level_list.insert("end", f"{'★ ' if level_id in self.favorites else ''}{level_id}  {name}")
        if self.visible_levels:
            index = self.visible_levels.index(previous) if previous in self.visible_levels else 0
            self.level_list.selection_set(index)
            self.level_list.see(index)
        self.show_level()

    def selected_level(self):
        selection = self.level_list.curselection()
        return self.visible_levels[selection[0]] if selection else None

    def show_level(self, _event=None):
        level_id = self.selected_level()
        for button in self.level_actions:
            button.configure(state="normal" if level_id else "disabled")
        if level_id:
            level = self.overrides.get(level_id, self.levels[level_id])
            paths = level["recipe"]["variants"][0]["paths"]
            origin = "工作台自定义关卡" if level_id in self.overrides else self.builtin_origin
            self.level_title.configure(text=f"{level_id} · {level['name']}")
            self.level_info.configure(text=f"{len(paths)} 路 · {len(level['waves'])} 波 · {GOALS[level['goal']]} · {origin} · {level.get('region', '')}")
        else:
            self.level_title.configure(text="无匹配关卡")
            self.level_info.configure(text="")
        self.draw_map()

    def draw_map(self):
        self.map.delete("all")
        level_id = self.selected_level()
        if level_id is None:
            return
        level = self.overrides.get(level_id, self.levels[level_id])
        width, height = self.map.winfo_width(), self.map.winfo_height()
        step = min((width - 46) / 14, (height - 46) / 7)
        if step <= 0:
            return

        def position(cell):
            return (width / 2 + (cell[0] - 7) * step, height / 2 + (cell[1] - 3.5) * step)

        recipe = level["recipe"]
        for x in range(15):
            for y in range(8):
                px, py = position((x, y))
                self.map.create_oval(px - 1, py - 1, px + 1, py + 1, fill="#b1ba9e", outline="")
        if self.layers["地形"].get():
            for cell in recipe.get("wetland_cells", []):
                x, y = position(cell)
                self.map.create_rectangle(x - 7, y - 7, x + 7, y + 7, fill="#b4d5dd", outline="")
            high = recipe.get("highground_pad", -1)
            if 0 <= high < len(recipe["pad_cells"]):
                x, y = position(recipe["pad_cells"][high])
                self.map.create_rectangle(x - 8, y - 8, x + 8, y + 8, fill="#e8c98c", outline="")
        colors = ("#795247", "#3e6d57", "#466c89", "#83598e")
        for index, (path, color) in enumerate(zip(recipe["variants"][0]["paths"], colors), 1):
            points = [coordinate for cell in path for coordinate in position(cell)]
            self.map.create_line(*points, fill=color, width=4, capstyle="round", joinstyle="round")
            x, y = position(path[0])
            if self.layers["入口/出口"].get():
                self.map.create_text(x - 12, y, text=str(index), fill=color)
                ex, ey = position(path[-1])
                self.map.create_text(ex + 12, ey, text="■", fill=color)
            if self.layers["首批来敌"].get():
                first = next((item["enemy"] for item in level["waves"][0]["spawns"] if item["lane"] == index - 1), "")
                self.map.create_text(x + 8, y - 13, text=first, anchor="w", fill=color)
        if self.layers["守位"].get():
            for cell in recipe["pad_cells"]:
                x, y = position(cell)
                self.map.create_oval(x - 4, y - 4, x + 4, y + 4, fill="#a7b979", outline="#65734f")
            for key, color, mark in (("seals","#8c8071","×"), ("treasure_cells","#b97e29","□")):
                for cell in level.get(key, []):
                    x,y = position(cell)
                    self.map.create_text(x,y,text=mark,fill=color)

    def historical_growth(self):
        if not self.growth_items:
            if self.process is not None:
                raise ValueError('先关闭当前游戏，再读取历史成长目录。')
            _, self.growth_items = runtime_campaign()
        return self.growth_items

    def validate_formal_catalog(self):
        try:
            levels, _ = Formal.catalog(GAME)
            total=sum(len(level["waves"]) for level in levels.values())
            self.status.set(f"新版目录签名校验通过 · {len(levels)}关 · {total}波（非通关测试）")
        except (OSError,ValueError,KeyError,TypeError) as error:
            self.status.set(f"新版目录校验失败 · {error}")

    def historical_drafts(self):
        if not OVERRIDES.is_file():
            return {}
        saved=read_json(OVERRIDES)
        return saved.get("maps",{}) if saved.get("version")==1 else {}

    def show_map_diff(self):
        level = self.selected_level()
        draft=self.historical_drafts().get(level)
        if not previewable_level(draft,level):
            self.status.set("此关无有效旧版草稿。新版正式图只读。")
            return
        path=next((path for _,_,row,path in catalog_entries(WORLD,GAME) if row["id"]==level),None)
        if path is None:return
        before = json.dumps(read_json(path), ensure_ascii=False, indent=2, sort_keys=True)
        after = json.dumps(draft, ensure_ascii=False, indent=2, sort_keys=True)
        diff = "\n".join(difflib.unified_diff(before.splitlines(), after.splitlines(),
                                              fromfile=f"{level} 内置", tofile=f"{level} 草稿", lineterm=""))
        popup = tk.Toplevel(self.window)
        popup.title(f"{level} 地图差异")
        popup.geometry("820x620")
        from workbench_pages import detail_panel, show
        show(detail_panel(popup), diff or "草稿与内置地图一致。")

    def toggle_favorite(self):
        level = self.selected_level()
        if level is None:
            return
        if level in self.favorites:
            self.favorites.remove(level)
        else:
            self.favorites.append(level)
        write_json(self.favorites_path, self.favorites)
        self.filter_levels()
        self.pages.refresh_favorites()

    def show_map_validation(self, report):
        popup = tk.Toplevel(self.window)
        popup.title("主线地图校验")
        popup.geometry("720x420")
        issues = report.get("issues", {})
        ttk.Label(popup, text=f"共检查 {report['levels']} 关 · {len(issues)} 个问题", padding=10).pack(anchor="w")
        listing = tk.Listbox(popup, exportselection=False)
        listing.pack(fill="both", expand=True, padx=12, pady=6)
        ids = list(issues)
        for level in ids:
            listing.insert("end", f"{level} · {issues[level]}")

        def locate():
            selected = listing.curselection()
            if selected and ids[selected[0]] in self.levels:
                self.search.set(ids[selected[0]])
                for var in self.filters:
                    var.set("全部")
                self.launch_level(True)
                popup.destroy()

        ttk.Button(popup, text="在编辑器打开选中关卡", command=locate).pack(pady=8)

    def export_map(self):
        level = self.selected_level()
        if level is None:
            return
        draft=self.historical_drafts().get(level)
        if not previewable_level(draft,level):
            self.status.set("此关卡没有已保存的旧版草稿。")
            return
        path = filedialog.asksaveasfilename(parent=self.window, defaultextension=".json",
                                            initialfile=f"{level.lower()}_draft.json")
        if path:
            write_json(Path(path), draft)

    def launch_scene(self):
        try:
            coins = parse_starting_coins(self.starting_coins.get())
        except ValueError as error:
            self.status.set(str(error))
            return
        self.launch_preview(
            self.mode.get(), self.level.get(), self.size.get(), self.large_text.get(), starting_coins=coins
        )

    def launch_level(self, editor):
        self.launch_preview("主战场", self.selected_level(), self.size.get(), self.large_text.get(), editor)

    def launch_preview(self, mode, level, size, large_text, editor=False, *, starting_coins=None, unlock="all"):
        if mode == "主战场" and level not in self.levels:
            self.status.set("请选择有效的主线关卡编号。")
            return
        title = f"旧版地图编辑器 · {level}" if editor else f"新版正式版 · {mode} · {level}"
        self.launch_runtime(title, {
            "action":"preview", "level":level or "G001", "mode":{"主战场":"main", "小院":"garden", "桌宠":"pet", "打字":"typing"}[mode],
            "wave":1, "phase":"prep", "unlock":unlock, "large":large_text, "editor":editor,
            "revision":"legacy" if editor else "signed-player",
            **({"starting_coins":starting_coins} if starting_coins is not None else {}),
            **({"extent":[int(part) for part in size.split("×")]} if mode == "主战场" and size != "跟随屏幕" else {}),
        })

    def run_check(self):
        title = self.check.get()
        check = CHECKS[title]
        self.start(title, lambda godot: check_command(check, godot), check)

    def launch_suite(self, name):
        self.start(GROUPS.get(name, "重跑选定检查"), lambda godot, run: [
            sys.executable, "-X", "utf8", str(TOOLS / "workbench_jobs.py"), name, str(run),
        ], "suite", suite=name)

    def launch_art(self, category, key):
        self.start("素材预览 · " + key, lambda godot: [
            godot, "--path", str(GAME), "--script", str(TOOLS / "workbench_art.gd"), "--", category, key,
        ], "art")

    def launch_cosmetics(self):
        self.start("商城配饰 · 锚点与遮罩", lambda godot: [
            godot, "--path", str(GAME), "--script", str(TOOLS / "workbench_cosmetics.gd"), "--",
            str(ROOT / "research/garden-guard/shop/anchor_draft.json"),
        ], "art")

    def launch_archive(self, path, expected=None):
        pack = path.with_suffix(".pck")
        if path.name.casefold() != "gardenguard.exe" or not path.is_file() or not pack.is_file():
            raise ValueError("请选择与 GardenGuard.pck 放在同一目录的 GardenGuard.exe。")
        artifact = {"exe":str(path), "sha256":sha256(path), "pck_sha256":sha256(pack)}
        if expected and artifact != expected:
            raise ValueError("历史发布包的文件指纹已变化，请重新选择。")
        self.start("历史发布包 · " + path.parent.name, lambda _godot: [str(path)], "archive", artifact=artifact)

    def launch_runtime(self, title, options, source_run=None):
        action = options["action"]
        if action == "formal_preview" or (action == "preview" and options.get("revision") != "legacy" and not options.get("editor")):
            options = Formal.preview_options(options)
            self.start(title if title.startswith("新版") else "新版正式版 · " + title,
                       lambda godot, run: Formal.command(godot, GAME, run, options),
                       "runtime", runtime=options, source_run=source_run)
            return
        if action == "campaign_trial":
            self.start("历史 S7 · " + title, lambda godot, run: trial_command(godot, run, options),
                       action, runtime=options, source_run=source_run)
            return
        if action not in {"preview", "performance", "simulate", "validate", "save", "fixture"}:
            raise ValueError("未知工作台任务。")
        if action == "save":
            for field, expected in [("sample", "sha256"), ("backup", "backup_sha256")]:
                if field in options and sha256(Path(options[field])) != options.get(expected):
                    raise ValueError("测试样本已改变，请重新选择。")
        def build(godot, run):
            config = run / "options.json"
            atomic_json(config, options)
            command = [godot, "--path", str(GAME), "--script", str(TOOLS / "workbench_runtime.gd")]
            if action in {"simulate", "validate", "save", "fixture"}:
                command.append("--headless")
            command += ["--", str(run / "report.json"), str(config), "--preview", "--test-user", "--legacy-test"]
            if options.get("large"):
                command.append("--qa-large-text")
            if options.get("mode", "main") == "main" and options.get("extent"):
                w, h = options["extent"]
                if w < 1280 or h < 720:
                    raise ValueError("主战场尺寸至少为 1280×720。")
                command.extend(["--qa-size", f"{w}x{h}"])
            return command
        self.start("历史 S7 · " + title, build, "runtime", runtime=options, source_run=source_run)

    def repeat_run(self, folder, record):
        if record.get("runtime", {}).get("action") == "fixture":
            self.pages.make_sample(record["runtime"]["kind"])
        elif record.get("runtime"):
            runtime=dict(record["runtime"])
            # Historic logs predate the revision field; replay them explicitly as
            # historical rather than silently substituting different game data.
            if runtime.get("action")=="preview" and "revision" not in runtime:
                runtime["revision"]="legacy"
            self.launch_runtime(record["title"], runtime, folder)
        elif record.get("suite"):
            self.launch_suite(record["suite"])
        elif record.get("artifact"):
            self.launch_archive(Path(record["artifact"]["exe"]), record["artifact"])
        elif record.get("check") in CHECKS.values():
            self.check.set(next(title for title, key in CHECKS.items() if key == record["check"]))
            self.run_check()
        else:
            self.status.set("请从素材页重新打开素材预览。")

    def snapshot_maps(self, target, runtime, source_run):
        if source_run:
            copy = source_run / "maps_snapshot.json"
            if copy.is_file():
                shutil.copyfile(copy, target)
            return
        if runtime["action"] == "validate":
            if OVERRIDES.is_file():
                shutil.copyfile(OVERRIDES, target)
            return
        ids = runtime.get("levels", [runtime.get("level")])
        legacy = {row["id"]:read_json(path) for _,_,row,path in catalog_entries(WORLD,GAME) if row["id"] in ids}
        draft = {}
        if OVERRIDES.is_file():
            saved = read_json(OVERRIDES)
            draft = saved.get("maps",{}) if saved.get("version")==1 else {}
        maps = {level:draft.get(level,legacy[level]) for level in legacy if previewable_level(draft.get(level,legacy[level]),level)}
        if maps:
            atomic_json(target, {"version":1, "maps":maps})

    def send_command(self, action, value=None):
        if self.process is None or self.record.get("runtime", {}).get("action") not in {"preview", "formal_preview", "performance", "campaign_trial"}:
            self.status.set("请先打开精确预览场景。")
            return
        atomic_json(self.log.parent / "command.json", {"id":str(time.time_ns()), "action":action, "value":value})
        if action == "close" and self.record["runtime"].get("action") == "campaign_trial":
            self.trial_close_requested = time.monotonic()

    def cancel_run(self):
        if self.process is None:
            self.status.set("当前没有可取消的任务。")
            return
        if self.record.get("runtime", {}).get("action") in {"preview", "formal_preview", "campaign_trial"}:
            self.send_command("close")
            return
        if messagebox.askyesno("取消运行", "取消当前任务及其子进程？", parent=self.window):
            self.stop_process("已取消")

    def stop_process(self, reason):
        if self.process.poll() is not None:
            return
        self.stop_reason = reason
        subprocess.run(["taskkill.exe", "/PID", str(self.process.pid), "/T", "/F"],
                       capture_output=True, creationflags=subprocess.CREATE_NO_WINDOW, check=False)

    def start(self, title, build_command, check=None, *, runtime=None, suite=None, source_run=None, artifact=None):
        if self.process is not None or self.catalog_loading:
            message = ("正在读取关卡目录，稍后可启动。" if self.catalog_loading else
                       "已有任务运行中。请关闭预览窗口，或在「检查与日志」里取消当前任务。")
            self.status.set(message)
            messagebox.showinfo("暂不能启动", message, parent=self.window)
            return
        self.status.set(f"正在启动 · {title}…")
        self.window.update_idletasks()
        run = None
        try:
            godot = "" if artifact else find_godot()
            self.process_slot.enter_context(game_slot(artifact["exe"] if artifact else godot))
            if runtime and runtime["action"]=="formal_preview" and not formal_idle():
                raise RuntimeError("已有游戏或 Godot 正在使用桌面，本次未开始。")
            run = WORK / "runs" / f"{time.time_ns()}_{check or 'preview'}"
            run.mkdir(parents=True)
            command = build_command(godot, run) if runtime or suite else build_command(godot)
            if check == "asset":
                command += ["-Report", str(run / "asset_check.json")]
            log = run / "run.log"
            env = {**os.environ, "GODOT_BIN": godot, "PYTHONIOENCODING": "utf-8"}
            env["GARDEN_GUARD_REPORT_DIR"] = str(run)
            if runtime and runtime["action"] == "formal_preview":
                env = {**Formal.environment(run), "GODOT_BIN":godot, "PYTHONIOENCODING":"utf-8",
                       "GARDEN_GUARD_REPORT_DIR":str(run)}
            elif runtime and runtime["action"] == "campaign_trial":
                env.update(isolated_trial_environment(run))
            elif runtime or artifact:
                profile = run / "profile"
                if runtime and runtime["action"] != "save":
                    map_snapshot = run / "maps_snapshot.json"
                    self.snapshot_maps(map_snapshot, runtime, source_run)
                    old_map = map_snapshot if source_run is not None else OVERRIDES
                    if old_map.is_file():
                        dest = profile / OVERRIDES.relative_to(PROFILE)
                        dest.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(old_map, dest)
                for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP"):
                    folder = profile / key.lower()
                    folder.mkdir(parents=True, exist_ok=True)
                    env[key] = str(folder)
            started = time.strftime("%Y-%m-%d %H:%M:%S")
            self.record = {"title":title, "state":"运行中", "started":started, "check":check, "suite":suite,
                           "runtime":runtime or {}, "engine":godot, "command":command,
                           "source":source_identity(), "platform":platform.platform()}
            if source_run:
                self.record["replay_of"] = source_run.name
            if artifact:
                self.record["artifact"] = artifact
            map_snapshot = run / "maps_snapshot.json"
            if map_snapshot.is_file():
                self.record["map_sha256"] = sha256(map_snapshot)
            elif runtime and runtime.get("level") in self.catalog_paths:
                self.record["map_sha256"] = sha256(self.catalog_paths[runtime["level"]])
            atomic_json(run / "run.json", self.record)
            with log.open("wb") as output:
                output.write(f"{started}  {title}\n{subprocess.list2cmdline(command)}\n\n".encode("utf-8"))
                output.flush()
                self.process = subprocess.Popen(
                    command, env=env, cwd=Path(artifact["exe"]).parent if artifact else TOOLS,
                    stdout=output, stderr=subprocess.STDOUT,
                    creationflags=subprocess.CREATE_NO_WINDOW,
                )
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
            self.process_slot.close()
            if run is not None and (run / "run.json").is_file():
                self.record.update(state="失败", error=str(error))
                atomic_json(run / "run.json", self.record)
            self.status.set(f"启动失败 · {error}")
            messagebox.showerror("启动失败", str(error), parent=self.window)
            return
        self.log = log
        self.active_check = check
        self.display_suite = check == "suite"
        self.started_monotonic = time.monotonic()
        self.stop_reason = ""
        self.trial_close_requested = None
        self.memory_samples = []
        self.status.set(f"运行中 · {title}")
        self.window.after(250, self.poll, title, started)

    def poll(self, title, started):
        code = self.process.poll()
        if code is None:
            if self.active_check == "campaign_trial" and not self.stop_reason:
                now = time.monotonic()
                if self.trial_close_requested is not None and now - self.trial_close_requested > 5:
                    self.stop_process("试炼未响应退出")
                elif not (self.log.parent / "report.json").is_file() and now - self.started_monotonic > 30:
                    self.stop_process("试炼启动超时")
            if self.record["runtime"].get("action") == "performance":
                counters = process_memory(self.process.pid)
                if counters:
                    self.memory_samples.append({"seconds":round(time.monotonic() - self.started_monotonic, 2), **counters})
            if self.active_check not in {"art", "suite", "archive", "campaign_trial"} and self.record["runtime"].get("action") not in {"preview", "formal_preview"}:
                seconds = time.monotonic() - self.started_monotonic
                limit = max(1300, self.record["runtime"].get("seconds", 0) + 45)
                if seconds > limit and not self.stop_reason:
                    self.stop_process("超时")
            # Keep polling even if a concurrent log write prevents this refresh.
            try:
                if self.active_check in {CHECKS[self.check.get()], "suite"}:
                    self.show_check()
                if self.active_check == "suite" and not self.stop_reason:
                    spent = int(time.monotonic() - self.started_monotonic)
                    self.status.set(f"运行中 · {title} · 已用 {spent} 秒")
            except (OSError, tk.TclError) as error:
                self.status.set(f"任务仍在运行 · 暂时无法读取日志 · {error}")
            finally:
                self.window.after(500, self.poll, title, started)
            return
        check = self.active_check
        self.process = None
        self.process_slot.close()
        action = self.record["runtime"].get("action")
        fatal, _ = engine_errors(self.log.read_text(encoding="utf-8", errors="replace")) if check in {"runtime", "art", "campaign_trial"} else ([], [])
        # Preview exit does not change the catalog. Never launch a blocking
        # refresh here, before the finished state reaches the UI and disk.
        report_path = self.log.parent / "report.json"
        missing_report = action and not report_path.is_file()
        result = self.stop_reason or ("失败" if code or fatal or missing_report else "通过")
        self.record.update(state=result, exit=code, seconds=round(time.monotonic() - self.started_monotonic, 2))
        if result=="通过" and action=="preview" and self.record["runtime"].get("editor") and not self.record.get("replay_of"):
            selected=self.record["runtime"].get("level")
            saved=self.log.parent / "profile" / OVERRIDES.relative_to(PROFILE)
            try:
                if saved.is_file():
                    draft=read_json(saved).get("maps",{}).get(selected)
                    if previewable_level(draft,selected):
                        old=self.historical_drafts()
                        old[selected]=draft
                        OVERRIDES.parent.mkdir(parents=True,exist_ok=True)
                        write_json(OVERRIDES,{"version":1,"maps":old})
            except (OSError,ValueError,TypeError) as error:
                self.record["draft_copy_error"]=str(error)
        if action == "save":
            sample = Path(self.record["runtime"]["sample"])
            self.record["sample_unchanged"] = sample.is_file() and sha256(sample) == self.record["runtime"]["sha256"]
        atomic_json(self.log.parent / "run.json", self.record)
        summary = f"{started} · {title} · {result} · 退出码 {code}"
        with self.log.open("a", encoding="utf-8") as output:
            if missing_report:
                output.write("\n本次任务没有生成报告。\n")
            output.write(f"\n{summary}\n")
        self.status.set(f"{title} · {result} · 退出码 {code}")
        try:
            self.show_check()
        except (OSError, tk.TclError):
            self.check_info.set("任务已结束，暂时无法显示日志。")
        if action == "performance":
            atomic_json(self.log.parent / "memory.json", self.memory_samples)
            if report_path.is_file():
                report = read_json(report_path)
                report["windows_memory"] = {
                    "samples":len(self.memory_samples),
                    "peak_bytes":max((sample["peak_working_set_bytes"] for sample in self.memory_samples), default=None),
                    "initial_bytes":self.memory_samples[0]["working_set_bytes"] if self.memory_samples else None,
                    "ending_bytes":self.memory_samples[-1]["working_set_bytes"] if self.memory_samples else None,
                }
                atomic_json(report_path, report)
        if action == "validate" and report_path.is_file():
            self.show_map_validation(read_json(report_path))
        self.pages.on_complete(report_path)

    def latest_log(self):
        if self.display_suite:
            return self.log
        check = CHECKS[self.check.get()]
        return next(iter(sorted((WORK / "runs").glob(f"*_{check}/run.log"), reverse=True)), None)

    def select_individual_check(self, *_):
        self.display_suite = False
        self.show_check()

    def show_check(self):
        log = self.latest_log()
        if log is None:
            self.check_info.set("暂无运行记录。")
            content = ""
        else:
            with log.open("rb") as source:
                source.seek(max(0, log.stat().st_size - 24000))
                content = source.read().decode("utf-8", errors="replace").strip()
            running = self.process is not None and log == self.log
            self.check_info.set("运行中…" if running else content.splitlines()[-1] if content else "日志为空")
        self.output.configure(state="normal")
        self.output.delete("1.0", "end")
        self.output.insert("1.0", content)
        self.output.see("end")
        self.output.configure(state="disabled")

    def open_check_log(self):
        log = self.latest_log()
        if log is not None:
            self.open_path(log)
        else:
            self.check_info.set("请先运行这项检查。")

    def open_path(self, path):
        try:
            os.startfile(path)
        except OSError as error:
            self.status.set(f"无法打开 · {error}")

    def close(self):
        if self.process is not None:
            self.status.set("请关闭预览窗口或等待检查结束，然后退出工作台。")
        else:
            self.window.destroy()


def main():
    import msvcrt

    (WORK / "runs").mkdir(parents=True, exist_ok=True)
    window = tk.Tk()
    with (WORK / "workbench.lock").open("a+b") as lock:
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            window.withdraw()
            messagebox.showinfo("游戏工作台", "这个项目的工作台已经打开。", parent=window)
            return
        Workbench(window)
        window.mainloop()


if __name__ == "__main__":
    main()
