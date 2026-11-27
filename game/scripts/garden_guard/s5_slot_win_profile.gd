extends RefCounted
## Level tuning in ascending line-count order. Shake is in cabinet pixels.
const LEVELS = [
	{"through": 1, "interval": .16, "extend": .15, "total": .56, "scale": 1.12,
		"coins": 6, "stars": 8, "shake": 0.0, "light": .62, "bulbs": 0, "rays": 0,
		"title": "", "audio": "reel_win_small"},
	{"through": 2, "interval": .16, "extend": .16, "total": .86, "scale": 1.18,
		"coins": 12, "stars": 16, "shake": 1.0, "light": .78, "bulbs": 0, "rays": 0,
		"title": "", "audio": "reel_win_double"},
	{"through": 4, "interval": .15, "extend": .155, "total": 1.39, "scale": 1.22,
		"coins": 24, "stars": 30, "shake": 2.0, "light": .90, "bulbs": 18, "rays": 7,
		"title": "多线大奖", "title_min_net": 15, "audio": "reel_win_big"},
	{"through": 7, "interval": .115, "extend": .135, "total": 1.91, "scale": 1.28,
		"coins": 40, "stars": 50, "shake": 3.0, "light": 1.0, "bulbs": 30, "rays": 11,
		"title": "超级大奖", "title_min_net": 63, "audio": "reel_win_super"},
	{"through": 8, "interval": .103, "extend": .13, "total": 2.35, "scale": 1.32,
		"coins": 64, "stars": 80, "shake": 4.0, "light": 1.0, "bulbs": 48, "rays": 14,
		"title": "满盘中奖", "audio": "reel_win_full_board", "full_board": true},
]

static func for_lines(count: int) -> Dictionary:
	for profile in LEVELS:
		if count <= profile.through:
			return profile
	return LEVELS[-1]
