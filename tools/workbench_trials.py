"""Campaign trial tab for the existing Garden Guard workbench."""
import json
import tkinter as tk
from tkinter import simpledialog, ttk

from play_campaign_s7 import campaign_catalog, trial_options
from workbench_pages import atomic_json

PROFILE_LABELS = {
    "正常养成": "C", "零天赋": "A", "低养成": "B", "高养成": "D", "满天赋": "A",
    "正常 · 守卫": "C-guard", "正常 · 种植": "C-field", "正常 · 设施": "C-tools",
    "当前预算上限": "E", "全守卫零天赋": "F", "超进度满成长": "G",
}
GROWTH_LABELS = {value: label for label, value in reversed(list(PROFILE_LABELS.items()))}
STAR_LABELS = {"随养成档案": None, "未开启": 0, "一星": 1, "二星": 2, "三星": 3, "自定义": None}
BLOCK_LABELS = {"S7-3C 单挡": "S7-3C", "S7-3B 多挡": "S7-3B"}
BLOCK_OPENINGS = {
    "早期补位": ("G004", "C", [("bigmouth", 3), ("bigmouth", 9), ("healer", 7)]),
    "双路线接敌 F 档": ("G099", "F", [("bigmouth", 5), ("bigmouth", 11), ("healer", 9), ("fog", 6)]),
    "霜冻冲锋": ("G250", "C", [("bigmouth", 7), ("healer", 4), ("mushroom", 5), ("longneck", 6)]),
}
PRESETS = {
    "零天赋全守卫": {"growth": "A", "recruits": "all", "partner_stars": 0},
    "G099 正常养成": {"level": "G099"},
    "G150 二星专精": {"level": "G150", "progress_after": 150, "partner_stars": 2, "starting_coins": 600000},
    "G250 三星专精": {"level": "G250", "progress_after": 250, "partner_stars": 3, "starting_coins": 1200000},
    "全成长极限测试": {"growth": "A", "recruits": "all", "max_talents": True,
                     "partner_stars": 3, "progress_after": 300, "starting_coins": 8000000},
    "蘑菇投手专项": {"level": "G100", "growth": "A", "recruits": "all", "partner_stars": 0},
    "长颈哨兵专项": {"level": "G100", "growth": "C-guard"},
    "路线设施专项": {"level": "S7M09", "growth": "C-tools"},
    "S7-3 护送候选": {"level": "S7-3/G225"},
    "S7-3 双筐候选": {"level": "S7-3/G125"},
    "S7-3 订单候选": {"level": "S7-3/G075"},
    "S7-3 终章候选": {"level": "S7-3/G300"},
    "S7-3 评审 · G101": {"level": "评审/G101"},
    "S7-3 评审 · G250": {"level": "评审/G250"},
    "S7-3 评审 · G300": {"level": "评审/G300"},
    "S7-3A · G035 订单": {"level": "校准/G035", "growth": "C-field"},
    "S7-3A · G067 入仓": {"level": "校准/G067", "growth": "C"},
    "S7-3A · G099 全守卫零天赋": {"level": "校准/G099", "growth": "F"},
    "S7-3 原版 · G102 经营对照": {"level": "评审/G102", "growth": "C"},
    "S7-3A · G102 经营对照": {"level": "校准/G102", "growth": "C"},
    "S7-3A · G125 双筐": {"level": "校准/G125", "growth": "C-guard"},
    "S7-3A · G150 专精": {"level": "校准/G150", "growth": "D"},
    "S7-3A · G225 分段护送": {"level": "校准/G225", "growth": "C"},
    "S7-3A · G300 终章": {"level": "校准/G300", "growth": "C"},
    "S7-3B · G035 订单提示": {"level": "战术/G035", "growth": "C-field"},
    "S7-3B · G099 全守卫零天赋": {"level": "战术/G099", "growth": "F"},
    "S7-3B · G050 首领教学": {"level": "战术/G050", "growth": "C"},
    "S7-3B · G100 冲锋与控制": {"level": "战术/G100", "growth": "C"},
    "S7-3B · G150 援军与群攻": {"level": "战术/G150", "growth": "C"},
    "S7-3B · G200 破防与术式": {"level": "战术/G200", "growth": "C"},
    "S7-3B · G250 霜冻冲锋": {"level": "战术/G250", "growth": "C"},
    "S7-3B · G300 终章": {"level": "战术/G300", "growth": "C"},
}
for preset in PRESETS.values():
    if "/" in preset.get("level", ""):
        preset["block_rules"] = "S7-3B"
for name, (level, growth, opening) in BLOCK_OPENINGS.items():
    PRESETS[f"S7-3C · {name}"] = {"level": level, "growth": growth,
                                  "opening": [{"actor": actor, "pad": pad} for actor, pad in opening]}


class CampaignTrials:
    def __init__(self, app, tabs, work):
        self.app = app
        self.path = work / "campaign_trial_presets.json"
        self.runs = work / "runs"
        self.catalog = campaign_catalog(include_candidates=True)
        self.custom = json.loads(self.path.read_text(encoding="utf-8")) if self.path.is_file() else {}
        self.options_ranks = {"talent_ranks": None, "partner_ranks": None}
        self.opening = []
        self.opening_level = ""
        self.last = None
        self.last_report = None
        self.page = ttk.Frame(tabs, padding=14)
        tabs.add(self.page, text="历史 S7 机制试炼")
        self.page.columnconfigure(0, weight=1)
        self.page.rowconfigure(2, weight=1)
        self.build_filters()
        self.build_catalog()
        self.build_settings()
        self.filter_levels()
        self.select_level("G001")

    def strip(self, row):
        bar = ttk.Frame(self.page)
        bar.grid(row=row, column=0, sticky="ew", pady=(0, 5))
        return bar

    def field(self, parent, name, default="", values=None, width=12):
        ttk.Label(parent, text=name).pack(side="left", padx=(0, 4))
        variable = tk.StringVar(value=default)
        widget = ttk.Entry(parent, textvariable=variable, width=width) if values is None else ttk.Combobox(
            parent, textvariable=variable, values=tuple(values), width=width, state="readonly")
        widget.pack(side="left", padx=(0, 11))
        return variable, widget

    def buttons(self, parent, actions):
        for label, command in actions:
            ttk.Button(parent, text=label, command=lambda cb=command: self.safe(cb)).pack(side="left", padx=(0, 6))

    def safe(self, action):
        try:
            action()
        except (OSError, ValueError, KeyError) as error:
            self.app.status.set(str(error))

    def build_filters(self):
        bar = self.strip(0)
        self.query, _ = self.field(bar, "搜索编号或名称", width=21)
        kinds = sorted({tag for row in self.catalog.values() for tag in row["tags"]})
        origins = sorted({row["origin"] for row in self.catalog.values()})
        self.kind, _ = self.field(bar, "玩法", "全部", ("全部", *kinds))
        self.origin, _ = self.field(bar, "目录", "全部", ("全部", *origins))
        facets = self.strip(1)
        self.facets = {}
        for key, label in (("region", "区域"), ("chapter", "章节"), ("difficulty", "难度"),
                           ("rules", "特殊规则"), ("test_status", "测试状态")):
            values = self.facet_values(key)
            self.facets[key] = self.field(facets, label, "全部", ("全部", *values), width=13)
        for value in (self.query, self.kind, self.origin, *(field[0] for field in self.facets.values())):
            value.trace_add("write", self.filter_levels)
        self.buttons(bar, [("刷新目录", self.reload)])

    def facet_values(self, key):
        values = set()
        for row in self.catalog.values():
            item = row[key]
            values.update(item if isinstance(item, list) else [item])
        values.discard("")
        if key == "chapter":
            return sorted(values, key=lambda chapter: int(chapter[1:-1]))
        return sorted(values)

    def build_catalog(self):
        panel = ttk.Frame(self.page)
        panel.grid(row=2, column=0, sticky="nsew", pady=(0, 6))
        panel.columnconfigure(0, weight=1)
        panel.rowconfigure(0, weight=1)
        columns = ("id", "name", "kind", "origin", "after", "goal")
        self.list = ttk.Treeview(panel, columns=columns, show="headings", selectmode="browse", height=9)
        self.list.grid(row=0, column=0, sticky="nsew")
        scroll = ttk.Scrollbar(panel, orient="vertical", command=self.list.yview)
        scroll.grid(row=0, column=1, sticky="ns")
        self.list.configure(yscrollcommand=scroll.set)
        labels = ("关卡", "名称", "玩法", "目录", "默认进度", "主要目标")
        for column, label, width in zip(columns, labels, (84, 178, 105, 158, 100, 330)):
            self.list.heading(column, text=label)
            self.list.column(column, width=width, stretch=column in ("name", "goal"))
        self.list.bind("<<TreeviewSelect>>", self.update_summary)
        self.list.bind("<Double-1>", lambda _event: self.safe(lambda: self.launch("battle")))

    def build_settings(self):
        bar = self.strip(3)
        self.after, _ = self.field(bar, "模拟通关数", width=7)
        self.wallet, _ = self.field(bar, "测试钱包", width=10)
        self.recruits, _ = self.field(bar, "守卫", "自然解锁", ("自然解锁", "全部解锁"))
        self.growth, _ = self.field(bar, "养成", "正常养成", (*PROFILE_LABELS, "自定义"), width=13)
        self.stars, _ = self.field(bar, "专精", "随养成档案", STAR_LABELS, width=13)
        self.block_rules, _ = self.field(bar, "阻挡", "S7-3C 单挡", BLOCK_LABELS, width=13)
        self.detail = tk.StringVar()
        ttk.Label(self.strip(4), textvariable=self.detail, wraplength=1010).pack(anchor="w")
        for value in (self.after, self.wallet, self.recruits, self.growth, self.stars, self.block_rules):
            value.trace_add("write", self.update_summary)
        bar = self.strip(5)
        self.preset, self.preset_widget = self.field(bar, "配置预设", "G099 正常养成", self.presets(), width=19)
        self.buttons(bar, [("载入", self.load_preset), ("保存…", self.save_preset), ("恢复关卡默认", self.reset),
                           ("自定义天赋…", lambda: self.edit_ranks("talents", "talent_ranks")),
                           ("自定义专精…", lambda: self.edit_ranks("partners", "partner_ranks"))])
        self.buttons(self.strip(6), [("新版试玩所选关", self.launch_current), ("历史试炼", lambda: self.launch("battle")), ("隔离主界面", lambda: self.launch("main")),
                                    ("天赋树", lambda: self.launch("talents")), ("伙伴专精", lambda: self.launch("partners")),
                                    ("小院建设", lambda: self.launch("garden")), ("同配置再挑战", self.relaunch)])
        self.buttons(self.strip(7), [("最近战斗报告", self.open_report), ("打开关卡配置", self.open_level),
                                    ("保存游戏截图", lambda: self.app.send_command("capture")),
                                    ("结束试炼", lambda: self.app.send_command("close"))])

    def presets(self):
        return {**PRESETS, **self.custom}

    def reload(self):
        self.catalog = campaign_catalog(include_candidates=True)
        for key, (value, widget) in self.facets.items():
            choices = ("全部", *self.facet_values(key))
            widget.configure(values=choices)
            if value.get() not in choices:
                value.set("全部")
        self.filter_levels()

    def filter_levels(self, *_):
        prior = self.selected_id()
        needle = self.query.get().strip().casefold()
        self.list.delete(*self.list.get_children())
        for level_id, row in self.catalog.items():
            if needle not in f"{level_id} {row['name']}".casefold():
                continue
            if self.kind.get() not in ("全部", *row["tags"]) or self.origin.get() not in ("全部", row["origin"]):
                continue
            if any(value.get() != "全部" and (value.get() not in row[key] if key == "rules" else value.get() != row[key])
                   for key, (value, _) in self.facets.items()):
                continue
            self.list.insert("", "end", iid=level_id,
                             values=(row["id"], row["name"], row["kind"], row["origin"], row["after"], row["goal"]))
        if prior and self.list.exists(prior):
            self.select_level(prior)
        elif self.list.get_children():
            self.select_level(self.list.get_children()[0])
        self.update_summary()

    def select_level(self, level_id):
        if self.list.exists(level_id):
            self.list.selection_set(level_id)
            self.list.see(level_id)

    def selected_id(self):
        return next(iter(self.list.selection()), "")

    def selected(self):
        if not self.selected_id():
            raise ValueError("请选择一关试炼。")
        return self.catalog[self.selected_id()]

    def settings(self):
        def number(variable):
            value = variable.get().strip()
            return int(value) if value else None

        growth = self.growth.get()
        stars = self.stars.get()
        return {"growth": PROFILE_LABELS.get(growth, "A"), "max_talents": growth == "满天赋",
                "block_rules": BLOCK_LABELS[self.block_rules.get()],
                "opening": self.opening if self.selected_id() == self.opening_level else [],
                "recruits": "all" if self.recruits.get() == "全部解锁" else "natural",
                "progress_after": number(self.after), "starting_coins": number(self.wallet),
                "partner_stars": STAR_LABELS[stars],
                "partner_ranks": self.options_ranks["partner_ranks"] if stars == "自定义" else None,
                "talent_ranks": self.options_ranks["talent_ranks"] if growth == "自定义" else None}

    def update_summary(self, *_):
        try:
            row = self.selected()
            options = trial_options(row, self.settings())
        except ValueError as error:
            self.detail.set(str(error))
            return
        after = options["progress_after"] if options["progress_after"] is not None else row["after"]
        revision = row["level"].get("content_revision", "—")
        opening = f"固定开场布阵 {len(options['opening'])} 位，切换阻挡规则沿用此阵容。" if options["opening"] else ""
        self.detail.set(f"{row['id']} {row['name']} · 修订 {revision} · 通关 {after} 关后 · {options['classification']}\n"
                        f"每次启动使用新隔离环境。{opening}")

    def apply(self, settings):
        self.opening = settings.get("opening", [])
        self.opening_level = settings.get("level", "")
        self.block_rules.set(next(label for label, rule in BLOCK_LABELS.items()
                                  if rule == settings.get("block_rules", "S7-3C")))
        self.options_ranks = {key: settings.get(key) for key in self.options_ranks}
        self.after.set("" if settings.get("progress_after") is None else settings["progress_after"])
        self.wallet.set("" if settings.get("starting_coins") is None else settings["starting_coins"])
        self.recruits.set("全部解锁" if settings.get("recruits") == "all" else "自然解锁")
        self.growth.set("满天赋" if settings.get("max_talents") else "自定义" if settings.get("talent_ranks") is not None
                        else GROWTH_LABELS.get(settings.get("growth", "C"), "正常养成"))
        stars = settings.get("partner_stars")
        self.stars.set("自定义" if settings.get("partner_ranks") is not None else
                       next(label for label, value in STAR_LABELS.items() if value == stars))
        self.update_summary()

    def reset(self):
        self.apply({})

    def load_preset(self):
        settings = self.presets()[self.preset.get()]
        if settings.get("level") in self.catalog:
            self.query.set("")
            self.kind.set("全部")
            self.origin.set("全部")
            for value, _ in self.facets.values():
                value.set("全部")
            self.select_level(settings["level"])
        elif settings.get("level"):
            self.app.status.set(f"{settings['level']} 尚未发行。保留当前关卡，应用所选成长配置。")
        self.apply(settings)

    def save_preset(self):
        row = self.selected()
        settings = self.settings()
        trial_options(row, settings)
        name = simpledialog.askstring("保存试炼配置", "配置名称", parent=self.page)
        if not name or not name.strip():
            return
        self.custom[name.strip()] = {"level": self.selected_id(), **settings}
        self.path.parent.mkdir(parents=True, exist_ok=True)
        atomic_json(self.path, self.custom)
        self.preset_widget.configure(values=tuple(self.presets()))
        self.preset.set(name.strip())

    def edit_ranks(self, kind, field):
        registry = self.app.historical_growth()
        items = {key: item for key, item in registry.items() if item["kind"] == kind}
        if not items:
            raise ValueError("当前成长目录尚未加载。请关闭游戏，再从「主线」刷新关卡。")
        ranks = dict(self.options_ranks[field] or {})
        popup = tk.Toplevel(self.page)
        popup.title("自定义天赋等级" if kind == "talents" else "自定义伙伴专精")
        popup.geometry("555x455")
        popup.transient(self.app.window)
        popup.grab_set()
        bar = ttk.Frame(popup, padding=8)
        bar.pack(fill="x")
        ttk.Label(bar, text="选择节点后设定等级。等级 0 清空该节点，天赋前置会补至 1 级。").pack(anchor="w")
        frame = ttk.Frame(popup, padding=8)
        frame.pack(fill="both", expand=True)
        table = ttk.Treeview(frame, columns=("title", "id", "rank"), show="headings", selectmode="browse")
        for column, label, width in (("title", "名称", 170), ("id", "节点", 180), ("rank", "当前 / 上限", 100)):
            table.heading(column, text=label)
            table.column(column, width=width)
        scroll = ttk.Scrollbar(frame, orient="vertical", command=table.yview)
        scroll.pack(side="right", fill="y")
        table.configure(yscrollcommand=scroll.set)
        table.pack(side="left", fill="both", expand=True)
        for key, item in items.items():
            table.insert("", "end", iid=key, values=(item["name"], key, f"{ranks.get(key, 0)} / {item['maximum']}"))
        row = ttk.Frame(popup, padding=8)
        row.pack(fill="x")
        rank, chooser = self.field(row, "设置等级", "0", ("0",), width=6)

        def selected(_event):
            if table.selection():
                key = table.selection()[0]
                chooser.configure(values=tuple(range(items[key]["maximum"] + 1)))
                rank.set(ranks.get(key, 0))

        def set_rank(_event):
            if table.selection():
                key = table.selection()[0]
                ranks[key] = int(rank.get())
                table.set(key, "rank", f"{ranks[key]} / {items[key]['maximum']}")

        def confirm():
            self.options_ranks[field] = ranks
            (self.growth if kind == "talents" else self.stars).set("自定义")
            popup.destroy()

        table.bind("<<TreeviewSelect>>", selected)
        chooser.bind("<<ComboboxSelected>>", set_rank)
        self.buttons(row, [("应用等级", confirm), ("取消", popup.destroy)])
        table.selection_set(next(iter(items)))

    def launch_current(self):
        row=self.selected()
        if row["id"] not in self.app.levels:
            raise ValueError("此历史样板没有新版对应关卡")
        self.app.launch_preview("主战场",row["id"],self.app.size.get(),self.app.large_text.get(),unlock="progress")

    def launch(self, target):
        row = self.selected()
        options = trial_options(row, self.settings(), target=target)
        if self.app.size.get() != "跟随屏幕":
            options["extent"] = [int(part) for part in self.app.size.get().split("×")]
        options["large"] = self.app.large_text.get()
        self.start(options)

    def start(self, options):
        self.app.launch_runtime(f"主线机制试炼 · {options['level']} · {options['classification']}", options)
        if self.app.process is not None and self.app.record.get("runtime") == options:
            self.last = options.copy()
            self.last_report = self.app.log.parent / "report.json"

    def relaunch(self):
        if self.last is None:
            raise ValueError("先启动一次试炼，再使用同配置挑战。")
        self.start({**self.last, "target": "battle"})

    def open_report(self):
        latest = self.last_report
        if latest is None or not latest.is_file():
            latest = next(iter(sorted(self.runs.glob("*_campaign_trial/report.json"), reverse=True)), None)
        if latest is None:
            raise ValueError("暂无战斗报告。")
        self.app.open_path(latest)

    def open_level(self):
        self.app.open_path(self.selected()["path"])
