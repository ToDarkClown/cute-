"""Unified original layered DSP synthesizer for all 7 B-tier active skills + 2 contact-beat events.
Zero external samples or demo audio. Outputs 22050Hz 16-bit PCM AudioStreamWAV .tres resources."""
from pathlib import Path
import math
import sys
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT_RES = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "game/assets/garden_guard/active_skill_fx"
SAVE_WAV_DIR = Path(sys.argv[2]) if len(sys.argv) > 2 else None
SR = 22050

def svf_sweep(noise: np.ndarray, freq_curve: np.ndarray, q_curve: np.ndarray, mode: str = "bp") -> np.ndarray:
    n = len(noise)
    out = np.empty(n, dtype=np.float64)
    low = 0.0
    band = 0.0
    f_arr = np.clip(2.0 * np.sin(math.pi * np.clip(freq_curve, 40.0, SR * 0.28) / SR), 0.005, 1.25)
    q_arr = np.clip(1.0 / np.maximum(0.55, q_curve), 0.05, 1.8)
    for i in range(n):
        f = f_arr[i]
        q = q_arr[i]
        high = noise[i] - low - q * band
        band += f * high
        low += f * band
        out[i] = band if mode == "bp" else (low if mode == "lp" else high)
    return out

def env_ad(t: np.ndarray, t0: float, attack: float, decay: float, power: float = 1.0) -> np.ndarray:
    d = t - t0
    active = d >= 0.0
    e = np.zeros_like(t)
    da = d[active]
    e[active] = (1.0 - np.exp(-da / max(0.001, attack))) * np.exp(-np.power(da / max(0.001, decay), power))
    return e

def save_clip(samples: np.ndarray, stem: str, target_peak: float = 0.78) -> None:
    dur = len(samples) / SR
    t = np.arange(len(samples), dtype=np.float64) / SR
    samples = samples * np.clip(t / 0.003, 0.0, 1.0) * np.clip((dur - t) / 0.032, 0.0, 1.0)
    samples = samples - np.mean(samples)
    peak = float(np.max(np.abs(samples)))
    y = samples * (target_peak / max(1e-6, peak))
    pcm = np.clip(np.round(y * 32767.0), -32768, 32767).astype("<i2")
    raw = pcm.tobytes()

    OUT_RES.mkdir(parents=True, exist_ok=True)
    tres = OUT_RES / f"{stem}.tres"
    tres.write_text(
        f'[gd_resource type="AudioStreamWAV" format=3]\n\n[resource]\nformat = 1\nmix_rate = {SR}\ndata = PackedByteArray('
        + ", ".join(str(b) for b in raw)
        + ")\n",
        encoding="utf8",
        newline="\n",
    )
    if SAVE_WAV_DIR is not None:
        SAVE_WAV_DIR.mkdir(parents=True, exist_ok=True)
        with wave.open(str(SAVE_WAV_DIR / f"{stem}.wav"), "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(raw)
    rms = float(np.sqrt(np.mean(y ** 2)))
    print(f"{stem:22s} dur={dur:.2f}s peak={20*math.log10(max(1e-6, float(np.max(np.abs(y))))):.1f}dBFS rms={20*math.log10(max(1e-6, rms)):.1f}dBFS")

# 1. whistle_focus (顺垄豆车 — turbo launch & wheel whoosh)
def synth_cart_launch() -> np.ndarray:
    rng = np.random.default_rng(3101)
    dur = 0.58
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    f_boot = 115.0 + 180.0 * np.exp(-t * 28.0)
    y += np.tanh(np.sin(np.cumsum(2.0 * math.pi * f_boot / SR)) * 1.4) * env_ad(t, 0.0, 0.004, 0.095, 1.3) * 0.52
    u = np.clip(t / 0.48, 0.0, 1.0)
    f_whoosh = 320.0 + 1450.0 * np.sin(u * math.pi) ** 0.75
    y += svf_sweep(rng.standard_normal(n), f_whoosh, np.full(n, 2.2), "bp") * env_ad(t, 0.008, 0.025, 0.30, 1.5) * 0.92
    f_roll = 140.0 + 95.0 * np.sin(u * math.pi)
    roll_mod = 0.65 + 0.35 * np.sin(2.0 * math.pi * (24.0 + 16.0 * u) * t)
    y += np.sin(np.cumsum(2.0 * math.pi * f_roll / SR)) * roll_mod * env_ad(t, 0.02, 0.03, 0.28, 1.3) * 0.22
    y += svf_sweep(rng.standard_normal(n), 2400.0 + 1400.0 * np.exp(-t * 8.0), np.full(n, 1.6), "bp") * env_ad(t, 0.005, 0.015, 0.24, 1.4) * 0.40
    return np.tanh(y * 1.12)

# 1b. cart_hit (顺垄豆车 — per real HP-loss impact crunch)
def synth_cart_hit() -> np.ndarray:
    rng = np.random.default_rng(3202)
    dur = 0.28
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    f_sub = 48.0 + 145.0 * np.exp(-t * 42.0)
    y += np.tanh(np.sin(np.cumsum(2.0 * math.pi * f_sub / SR)) * 1.8) * env_ad(t, 0.0, 0.002, 0.115, 1.35) * 0.90
    for freq, amp, dec in ((285.0, 0.46, 0.065), (540.0, 0.32, 0.045), (920.0, 0.20, 0.032)):
        y += np.sin(2.0 * math.pi * freq * t) * env_ad(t, 0.0, 0.0015, dec, 1.2) * amp
    y += svf_sweep(rng.standard_normal(n), 2800.0 * np.exp(-t * 16.0) + 720.0, np.full(n, 1.9), "bp") * env_ad(t, 0.0, 0.001, 0.048, 1.4) * 0.84
    for tk, fk in ((0.018, 1480.0), (0.038, 1920.0)):
        dk = np.maximum(0.0, t - tk)
        m = t >= tk
        y[m] += np.sin(2.0 * math.pi * fk * dk[m]) * np.exp(-dk[m] * 75.0) * 0.26
    return np.tanh(y * 1.22)

# 2. radish_aid (萝卜汤 — warm spring pour + radiant harp/marimba Cmaj9 arpeggio)
def synth_radish_aid() -> np.ndarray:
    rng = np.random.default_rng(3303)
    dur = 0.86
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    f_w = 520.0 + 1350.0 * np.clip(t / 0.28, 0.0, 1.0) ** 0.8
    y += svf_sweep(rng.standard_normal(n), f_w, np.full(n, 2.4), "bp") * env_ad(t, 0.0, 0.018, 0.19, 1.5) * 0.34
    for bt0, f0, f1 in ((0.008, 290.0, 620.0), (0.048, 390.0, 860.0), (0.095, 520.0, 1080.0)):
        d = np.maximum(0.0, t - bt0)
        m = (t >= bt0) & (d < 0.09)
        fb = f0 + (f1 - f0) * (1.0 - np.exp(-d[m] * 42.0))
        y[m] += np.sin(np.cumsum(2.0 * math.pi * fb / SR)) * np.exp(-d[m] * 46.0) * (1.0 - np.exp(-d[m] * 500.0)) * 0.34
    notes = [
        (0.045, 523.25, 0.42, 0.36), (0.088, 659.25, 0.44, 0.38),
        (0.132, 783.99, 0.48, 0.40), (0.178, 987.77, 0.46, 0.42),
        (0.224, 1174.66, 0.50, 0.44), (0.272, 1567.98, 0.44, 0.46),
    ]
    for nt0, freq, amp, dec in notes:
        d = np.maximum(0.0, t - nt0)
        m = t >= nt0
        env = (1.0 - np.exp(-d[m] * 380.0)) * np.exp(-d[m] / dec)
        shimmer = 1.0 + 0.08 * np.sin(2.0 * math.pi * 6.5 * d[m])
        tone = (
            0.66 * np.sin(2.0 * math.pi * freq * d[m])
            + 0.22 * np.sin(2.0 * math.pi * freq * 2.0 * d[m]) * np.exp(-d[m] * 7.5)
            + 0.12 * np.sin(2.0 * math.pi * freq * 3.01 * d[m]) * np.exp(-d[m] * 14.0)
        )
        y[m] += tone * env * shimmer * amp
    for freq in (261.63, 392.00):
        y += np.sin(2.0 * math.pi * freq * t) * env_ad(t, 0.04, 0.08, 0.42, 1.4) * 0.16
    return np.tanh(y * 0.92)

# 3. grass_hedge (扫叶大耙 — B-tier dual hurricane crescent + bamboo rake scrape + leaf storm)
def synth_grass_hedge() -> np.ndarray:
    rng = np.random.default_rng(20261299)
    dur = 0.86
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    f_in = 700.0 + 2400.0 * np.clip(t / 0.06, 0.0, 1.0) ** 1.6
    in_env = np.where((t >= 0.0) & (t < 0.068), np.sin(np.clip(t / 0.068, 0.0, 1.0) * math.pi) ** 1.2, 0.0)
    y += svf_sweep(rng.standard_normal(n), f_in, np.full(n, 3.4), "bp") * in_env * 0.36
    onset_t = 0.042
    scrape_bp = svf_sweep(rng.standard_normal(n), 1650.0 + 1800.0 * np.exp(-np.maximum(0.0, t - onset_t) * 28.0), np.full(n, 2.2), "bp")
    tine_clicks = np.zeros(n, dtype=np.float64)
    for k in range(5):
        tk = onset_t + k * 0.0075
        dk = np.maximum(0.0, t - tk)
        m = (t >= tk) & (dk < 0.04)
        freq_k = (620.0 + k * 145.0) * (1.0 + 0.35 * np.exp(-dk * 90.0))
        tine_clicks[m] += np.sin(2.0 * math.pi * freq_k[m] * dk[m]) * np.exp(-dk[m] * 95.0) * (0.24 - k * 0.025)
    y += scrape_bp * env_ad(t, onset_t, 0.003, 0.075, 1.2) * 0.72 + tine_clicks * 0.55
    d_sub = np.maximum(0.0, t - onset_t)
    f_sub1 = 44.0 + 115.0 * np.exp(-d_sub * 24.0)
    y += np.tanh(np.sin(np.cumsum(2.0 * math.pi * f_sub1 / SR)) * 1.45) * env_ad(t, onset_t, 0.005, 0.19, 1.25) * 0.62
    d_fl = np.maximum(0.0, t - 0.042)
    p_fl = np.cumsum(2.0 * math.pi * (2400.0 * np.exp(-d_fl * 28.0) + 520.0) / SR)
    y += (np.sin(p_fl) * 0.6 + np.sin(p_fl * 1.52) * 0.4) * env_ad(t, 0.042, 0.002, 0.075, 1.4) * 0.34
    g1_u = np.clip((t - 0.05) / 0.50, 0.0, 1.0)
    f_g1 = 220.0 + 760.0 * np.sin(g1_u * math.pi) ** 0.85
    y += svf_sweep(rng.standard_normal(n), f_g1, 1.65 + 1.45 * np.sin(g1_u * math.pi), "bp") * env_ad(t, 0.048, 0.022, 0.31, 1.45) * 1.15
    f_air = 1250.0 + 2850.0 * np.sin(np.clip((t - 0.045) / 0.38, 0.0, 1.0) * math.pi) ** 0.75
    y += svf_sweep(rng.standard_normal(n), f_air, np.full(n, 1.35), "bp") * env_ad(t, 0.045, 0.016, 0.29, 1.35) * 0.78
    g2_u = np.clip((t - 0.125) / 0.44, 0.0, 1.0)
    f_g2 = 380.0 + 1080.0 * np.sin(g2_u * math.pi) ** 0.8
    y += svf_sweep(rng.standard_normal(n), f_g2, np.full(n, 2.3), "bp") * env_ad(t, 0.125, 0.018, 0.26, 1.4) * 0.92
    d2 = np.maximum(0.0, t - 0.125)
    p_swirl = np.cumsum(2.0 * math.pi * (680.0 + 340.0 * np.sin(np.clip(d2 / 0.36, 0.0, 1.0) * math.pi)) / SR)
    y += np.sin(p_swirl) * env_ad(t, 0.125, 0.035, 0.22, 1.5) * 0.16
    leaf_band = svf_sweep(rng.standard_normal(n), np.full(n, 3600.0), np.full(n, 1.8), "bp")
    leaf_env = np.zeros(n, dtype=np.float64)
    for _ in range(42):
        gt0 = 0.085 + rng.uniform(0.0, 0.46)
        gd = rng.uniform(0.018, 0.048)
        amp = rng.uniform(0.4, 1.0) * (1.0 - (gt0 - 0.085) / 0.56)
        leaf_env += env_ad(t, gt0, 0.004, gd, 1.6) * max(0.05, amp)
    y += leaf_band * np.tanh(leaf_env * 0.55) * 0.58
    return np.tanh(y * 1.20)

# 4. radish_decoy (弹弓稻草人 — sky-drop swoosh + wooden post thud into turf + hay rustle + jaunty woodblock ready!)
def synth_scarecrow_drop() -> np.ndarray:
    rng = np.random.default_rng(3505)
    dur = 0.72
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    # 0.00..0.065s: descending cartoon drop whistle ("fweeoo-")
    m_drop = t < 0.072
    f_drop = 1550.0 * np.exp(-t[m_drop] * 26.0) + 340.0
    y[m_drop] += np.sin(np.cumsum(2.0 * math.pi * f_drop / SR)) * np.sin(t[m_drop] / 0.072 * math.pi) * 0.34
    y += svf_sweep(rng.standard_normal(n), 2100.0 * np.exp(-t * 18.0) + 450.0, np.full(n, 2.2), "bp") * env_ad(t, 0.0, 0.006, 0.055, 1.3) * 0.45
    # 0.058s: juicy wooden post plant into soil ("THUNK-POK!")
    t_land = 0.058
    d = np.maximum(0.0, t - t_land)
    f_thud = 62.0 + 135.0 * np.exp(-d * 38.0)
    y += np.tanh(np.sin(np.cumsum(2.0 * math.pi * f_thud / SR)) * 1.7) * env_ad(t, t_land, 0.003, 0.13, 1.35) * 0.92
    # Woody hollow knock harmonics
    for wf, wa, wd in ((245.0, 0.48, 0.085), (412.0, 0.36, 0.060), (760.0, 0.22, 0.036)):
        y += np.sin(2.0 * math.pi * wf * d) * env_ad(t, t_land, 0.002, wd, 1.2) * wa
    # Crispy golden straw rustle burst ("pshhh-chhk!")
    hay = svf_sweep(rng.standard_normal(n), np.full(n, 3300.0), np.full(n, 1.5), "bp")
    y += hay * env_ad(t, t_land + 0.012, 0.008, 0.16, 1.45) * 0.46
    # Playful two-note wooden marimba "ready for duty!" bounce at +115ms & +175ms
    for mt, mf, ma in ((0.120, 523.25, 0.34), (0.185, 698.46, 0.40)):
        dm = np.maximum(0.0, t - mt)
        mm = t >= mt
        y[mm] += (0.75 * np.sin(2.0 * math.pi * mf * dm[mm]) + 0.25 * np.sin(2.0 * math.pi * mf * 2.0 * dm[mm]) * np.exp(-dm[mm] * 18.0)) * (1.0 - np.exp(-dm[mm] * 500.0)) * np.exp(-dm[mm] / 0.14) * ma
    return np.tanh(y * 1.12)

# 4b. straw_shot (弹弓稻草人 — real shot elastic slingshot "TWANG-POP!")
def synth_straw_shot() -> np.ndarray:
    rng = np.random.default_rng(3555)
    dur = 0.26
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    # 0.00..0.09s: rubber-band slingshot twang upward chirp ("boing-zip!")
    f_tw = 260.0 + 520.0 * (1.0 - np.exp(-t * 36.0)) + 120.0 * np.sin(2.0 * math.pi * 45.0 * t) * np.exp(-t * 28.0)
    y += np.sin(np.cumsum(2.0 * math.pi * f_tw / SR)) * env_ad(t, 0.0, 0.002, 0.075, 1.35) * 0.62
    y += svf_sweep(rng.standard_normal(n), 2800.0 * np.exp(-t * 14.0) + 900.0, np.full(n, 2.4), "bp") * env_ad(t, 0.005, 0.003, 0.065, 1.4) * 0.44
    # 0.115s: crisp pebble hit pop ("PAK!") synced to projectile arrival
    t_hit = 0.115
    dh = np.maximum(0.0, t - t_hit)
    mh = t >= t_hit
    fh = 190.0 + 380.0 * np.exp(-dh[mh] * 55.0)
    y[mh] += np.sin(np.cumsum(2.0 * math.pi * fh / SR)) * np.exp(-dh[mh] * 44.0) * (1.0 - np.exp(-dh[mh] * 700.0)) * 0.68
    y += svf_sweep(rng.standard_normal(n), np.full(n, 2600.0), np.full(n, 1.8), "bp") * env_ad(t, t_hit, 0.001, 0.036, 1.5) * 0.56
    return np.tanh(y * 1.18)

# 5. bean_bomb (开工鼓 — double-beat festival war-drum + bright cymbal rally)
def synth_bean_bomb() -> np.ndarray:
    rng = np.random.default_rng(3404)
    dur = 0.84
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    for bt0, f_hi, f_lo, amp, dec in ((0.000, 148.0, 66.0, 0.88, 0.17), (0.155, 168.0, 74.0, 1.08, 0.26)):
        d = np.maximum(0.0, t - bt0)
        m = t >= bt0
        f_skin = f_lo + (f_hi - f_lo) * np.exp(-d[m] * 28.0)
        p_skin = np.cumsum(2.0 * math.pi * f_skin / SR)
        body = 0.78 * np.sin(p_skin) + 0.26 * np.sin(p_skin * 1.59) * np.exp(-d[m] * 14.0) + 0.14 * np.sin(p_skin * 2.14) * np.exp(-d[m] * 24.0)
        y[m] += np.tanh(body * 1.55) * (1.0 - np.exp(-d[m] * 650.0)) * np.exp(-d[m] / dec) * amp
        y[m] += svf_sweep(rng.standard_normal(len(d[m])), np.full(len(d[m]), 1950.0), np.full(len(d[m]), 1.6), "bp") * np.exp(-d[m] * 68.0) * (amp * 0.42)
    cym = svf_sweep(rng.standard_normal(n), np.full(n, 4600.0), np.full(n, 1.4), "bp")
    cym2 = svf_sweep(rng.standard_normal(n), np.full(n, 2900.0), np.full(n, 3.2), "bp")
    y += (cym * 0.52 + cym2 * 0.34) * env_ad(t, 0.155, 0.006, 0.36, 1.25) * 0.65
    for ct0, cfreq, camp in ((0.158, 392.0, 0.24), (0.205, 587.33, 0.26), (0.255, 783.99, 0.28)):
        d = np.maximum(0.0, t - ct0)
        m = t >= ct0
        y[m] += (np.sin(2.0 * math.pi * cfreq * d[m]) + 0.35 * np.sin(2.0 * math.pi * cfreq * 2.0 * d[m])) * np.exp(-d[m] * 8.5) * (1.0 - np.exp(-d[m] * 400.0)) * camp
    for vt0, vf in ((0.185, 2200.0), (0.235, 2550.0), (0.285, 2900.0)):
        d = np.maximum(0.0, t - vt0)
        m = (t >= vt0) & (d < 0.085)
        fv = vf * np.exp(-d[m] * 18.0) + 600.0
        y[m] += svf_sweep(rng.standard_normal(int(np.sum(m))), fv, np.full(len(fv), 2.8), "bp") * np.exp(-d[m] * 34.0) * 0.34
    return np.tanh(y * 1.14)

# 6. quiet_whistle (收声哨 — piercing brass whistle cut short -> razor glass-string SNAP! -> mute drop)
def synth_quiet_whistle() -> np.ndarray:
    rng = np.random.default_rng(3606)
    dur = 0.68
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    # 0.00..0.082s: sharp piercing pea-whistle sweep upward that HARD-STOPS on the snap beat!
    m_w = t < 0.084
    tw = t[m_w]
    fw = 1650.0 + 780.0 * (tw / 0.084) ** 0.75 + 55.0 * np.sin(2.0 * math.pi * 62.0 * tw)
    pw = np.cumsum(2.0 * math.pi * fw / SR)
    w_env = np.clip(tw / 0.006, 0.0, 1.0) * np.clip((0.084 - tw) / 0.005, 0.0, 1.0)
    y[m_w] += (0.76 * np.sin(pw) + 0.20 * np.sin(pw * 2.0)) * w_env * 0.56
    y[m_w] += svf_sweep(rng.standard_normal(len(tw)), np.full(len(tw), 3200.0), np.full(len(tw), 3.0), "bp") * w_env * 0.25

    # 0.078s: iconic "KACHA!!" sonic scissor snap + crystalline warning-shatter!
    t_snap = 0.078
    ds = np.maximum(0.0, t - t_snap)
    ms = t >= t_snap
    # Razor high-frequency snap crack
    y += svf_sweep(rng.standard_normal(n), 4200.0 * np.exp(-ds * 18.0) + 1200.0, np.full(n, 2.2), "bp") * env_ad(t, t_snap, 0.001, 0.055, 1.5) * 0.88
    # Crystalline glass/prism shatter chimes (inharmonic cool shimmer!)
    for cf, ca, cdec, delay in (
        (2340.0, 0.34, 0.14, 0.000),
        (3120.0, 0.28, 0.12, 0.012),
        (1780.0, 0.30, 0.16, 0.022),
        (2890.0, 0.22, 0.11, 0.038),
    ):
        dt_c = np.maximum(0.0, t - (t_snap + delay))
        mc = t >= (t_snap + delay)
        y[mc] += np.sin(2.0 * math.pi * cf * dt_c[mc]) * (1.0 - np.exp(-dt_c[mc] * 800.0)) * np.exp(-dt_c[mc] / cdec) * ca

    # Decisive downward mute-seal pitch drop ("BEEP-KACHA-vwoom!") — unmistakably NOT damage!
    f_drop = 620.0 * np.exp(-ds[ms] * 9.5) + 145.0
    y[ms] += np.sin(np.cumsum(2.0 * math.pi * f_drop / SR)) * np.exp(-ds[ms] / 0.18) * (1.0 - np.exp(-ds[ms] * 400.0)) * 0.56
    return np.tanh(y * 1.15)

# 7. store_bolt (应急修补 — two solid wooden mallet taps "TOK-CLINK!" + reassuring warm chime)
def synth_store_bolt() -> np.ndarray:
    rng = np.random.default_rng(3707)
    dur = 0.72
    n = int(round(dur * SR))
    t = np.arange(n, dtype=np.float64) / SR
    y = np.zeros(n, dtype=np.float64)
    # Two crisp craftsman timber-bolt taps at 0.00s and 0.125s
    for kt, base_f, amp in ((0.000, 265.0, 0.78), (0.125, 330.0, 0.86)):
        d = np.maximum(0.0, t - kt)
        m = t >= kt
        f_w = base_f * (1.0 + 0.55 * np.exp(-d[m] * 70.0))
        knock = 0.65 * np.sin(np.cumsum(2.0 * math.pi * f_w / SR)) + 0.28 * np.sin(2.0 * math.pi * base_f * 2.38 * d[m]) * np.exp(-d[m] * 32.0)
        y[m] += knock * (1.0 - np.exp(-d[m] * 800.0)) * np.exp(-d[m] / 0.075) * amp
        # Bright little metallic bolt clink on top of the wood knock
        y[m] += np.sin(2.0 * math.pi * (base_f * 5.8) * d[m]) * np.exp(-d[m] / 0.045) * (amp * 0.34)
        y[m] += svf_sweep(rng.standard_normal(len(d[m])), np.full(len(d[m]), 2400.0), np.full(len(d[m]), 1.9), "bp") * np.exp(-d[m] * 75.0) * (amp * 0.36)

    # Reassuring warm ascending "+1 Durability restored!" marimba + bell cadence (0.14s -> 0.65s)
    for nt, nf, na, ndec in (
        (0.140, 587.33, 0.42, 0.26),  # D5
        (0.220, 739.99, 0.44, 0.28),  # F#5
        (0.300, 880.00, 0.50, 0.34),  # A5
        (0.375, 1174.66, 0.42, 0.32), # D6 bright sparkle!
    ):
        dn = np.maximum(0.0, t - nt)
        mn = t >= nt
        tone = 0.72 * np.sin(2.0 * math.pi * nf * dn[mn]) + 0.22 * np.sin(2.0 * math.pi * nf * 2.0 * dn[mn]) * np.exp(-dn[mn] * 10.0)
        y[mn] += tone * (1.0 - np.exp(-dn[mn] * 420.0)) * np.exp(-dn[mn] / ndec) * na
    return np.tanh(y * 1.05)

def main() -> None:
    clips = [
        ("skill_whistle_focus", synth_cart_launch(), 0.70),
        ("skill_cart_hit",      synth_cart_hit(),    0.76),
        ("skill_radish_aid",    synth_radish_aid(),  0.78),
        ("skill_grass_hedge",   synth_grass_hedge(), 0.80),
        ("skill_radish_decoy",  synth_scarecrow_drop(), 0.78),
        ("skill_straw_shot",    synth_straw_shot(),  0.74),
        ("skill_bean_bomb",     synth_bean_bomb(),   0.80),
        ("skill_quiet_whistle", synth_quiet_whistle(), 0.80),
        ("skill_store_bolt",    synth_store_bolt(),  0.78),
    ]
    for stem, samples, peak in clips:
        save_clip(samples, stem, peak)

if __name__ == "__main__":
    main()
