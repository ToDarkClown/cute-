extends RefCounted

const BRICKS := {
	"F": [1, 5, "e67e55"],
	"W": [2, 5, "d19a5e"],
	"S": [3, 5, "9db58a"],
	"X": [1, 5, "eb9f55"],
	"G": [2, 9, "ffcf65"],
	"L": [1, 5, "bca2e4"],
	"#": [0, 0, "7f9b83"],
}
# Name, seconds (or instant), strength, tint, drop weight.
const POWERS := {
	"triple": ["三重球", 0.0, 3, "a3e6e5", 13],
	"storm": ["弹球风暴", 0.0, 6, "8ec9ff", 5],
	"fire": ["火焰穿透", 11.0, 2, "ff9565", 10],
	"blast": ["爆炸球", 10.0, 52, "ffb885", 8],
	"wide": ["巨型挡板", 13.0, 1.56, "b9dc80", 14],
	"slow": ["弹球减速", 10.0, .73, "95d8ec", 11],
	"magnet": ["磁力挡板", 12.0, 1.9, "f7aaca", 9],
	"net": ["底部保护网", 14.0, 2, "95e4bb", 12],
	"gold": ["黄金球", 11.0, 2, "ffdf76", 9],
	"rapid": ["自动连射", 10.0, .28, "edb0f7", 9],
}
const MAX_BALLS := 8
const MAX_DROPS := 12
const MAX_SHOTS := 8
const DROP_CHANCE := 0.20
const DROP_SPEED := 96.0
const DROP_INTERVAL := .42
const CHAIN_RADIUS := 59.0
const BOLT_SPEED := 510.0

# Independent original board data. Rows are eight cells wide.
const LEVELS := [
	["初收果畦", ["..FFFF..", ".FFWWFF.", "..LFF..."], "triple"],
	["红果熟了", ["....W...", "..F.FW..", ".FFXFFF.", ".FFFFFF.", "..FFLF..", "...FF..."], "fire"],
	["篱边小屋", ["...GG...", "..WFFW..", ".WFFFFW.", ".SF..FS.", ".FFLLFF."], "wide"],
	["向阳花", ["...FF...", ".F.GG.F.", "..FXLF..", ".F.FF.F.", "...WW...", "..FWWF.."], "blast"],
	["坡地果梯", ["F.......", "LF......", ".FWF....", "..FXWF..", "...FFSFF"], "slow"],
	["草木花环", ["..FWGF..", ".F....F.", "F..LL..F", ".S....S.", "..FXWF.."], "magnet"],
	["金穗宝库", ["..WGGW..", ".WGGGGW.", ".SL..LS.", "..F..F.."], "gold"],
	["爆栗谷", [".FX..XF.", "..XXXX..", ".F.XX.F.", "..L..L.."], "storm"],
	["石径背面", ["..FGGF..", ".S.XX.S.", ".#F..F#.", "..L..L.."], "net"],
	["风车果园", [".F.WW.F.", ".FXWW...", "..LFGL..", "...WWXF.", ".F.WW.F."], "rapid"],
	["双桥花圃", ["LFF..FFL", ".W####W.", "..FXXF..", ".G....G.", "F.F..F.F"], "fire"],
	["山莓溪谷", ["SFF..FFS", "LFW..WFL", ".FX..XF.", "..GFFG..", "...FF..."], "blast"],
	["丰收列车", ["GG..GG..", "FXXFXFFL", "WWSSSSWW", ".L....L."], "rapid"],
	["月下满仓", ["..GLLG..", "FSWXXWSF", "F.#FF#.F", ".XFFGFX.", "..LWWL.."], "storm"],
]
