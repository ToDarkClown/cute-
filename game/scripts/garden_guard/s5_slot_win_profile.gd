extends RefCounted
## Level tuning in ascending line-count order. Shake is in cabinet pixels.
## 五档阶梯正反馈（C+B 融合精修版）：
## T1(1线·×0.5) 轻脆克制不喧宾夺主；T2(2线·×2.5) 强化双线赚翻感；
## T3(3~4线·×5/×12) / T4(5~6线·×20/×40) / T5(8线·×100) 逐级解放摇杆充能发炮、中心大金字破档砸击与狂欢爆金。
const LEVELS = [
	{"through": 1, "tier": 1, "interval": .16, "extend": .15, "total": .96, "scale": 1.15,
		"coins": 10, "stars": 12, "confetti": 0, "shake": 0.0, "light": .72,
		"bulbs": 0, "rays": 0, "flash": 0.0, "hit_stop": 0.0,
		"hero_banner": false, "orb_launch": false, "roll_dur": 0.0,
		"title": "", "audio": "reel_win_small"},
	{"through": 2, "tier": 2, "interval": .145, "extend": .15, "total": 1.48, "scale": 1.24,
		"coins": 26, "stars": 26, "confetti": 14, "shake": 2.6, "light": .90,
		"bulbs": 20, "rays": 6, "flash": .18, "hit_stop": .024,
		"hero_banner": false, "orb_launch": false, "roll_dur": 0.0,
		"title": "双线赚翻", "title_min_net": 1, "audio": "reel_win_double"},
	{"through": 4, "tier": 3, "interval": .14, "extend": .145, "total": 2.38, "scale": 1.28,
		"coins": 36, "stars": 42, "confetti": 34, "shake": 4.8, "light": .96,
		"bulbs": 28, "rays": 10, "flash": .26, "hit_stop": .038,
		"hero_banner": true, "orb_launch": true, "roll_dur": .82,
		"title": "多线大奖", "title_min_net": 15, "audio": "reel_win_big"},
	{"through": 7, "tier": 4, "interval": .115, "extend": .135, "total": 2.85, "scale": 1.32,
		"coins": 52, "stars": 60, "confetti": 56, "shake": 6.8, "light": 1.0,
		"bulbs": 38, "rays": 14, "flash": .34, "hit_stop": .055,
		"hero_banner": true, "orb_launch": true, "roll_dur": 1.05,
		"title": "超级大奖", "title_min_net": 63, "audio": "reel_win_super"},
	{"through": 8, "tier": 5, "interval": .103, "extend": .13, "total": 3.45, "scale": 1.36,
		"coins": 64, "stars": 80, "confetti": 84, "shake": 9.2, "light": 1.0,
		"bulbs": 48, "rays": 18, "flash": .44, "hit_stop": .075,
		"hero_banner": true, "orb_launch": true, "roll_dur": 1.28,
		"title": "满盘中奖", "audio": "reel_win_full_board", "full_board": true},
]

static func for_lines(count: int) -> Dictionary:
	for profile in LEVELS:
		if count <= int(profile.through):
			return profile
	return LEVELS[-1]
