"""跑灯水果机 V3.3 机械播报：生成、复古后期与安装。

默认只写「参考试听」目录，不进入游戏资源，因为 Windows 内置语音合成音色的
商用再分发授权没有明确结论（见 design/garden-guard 的交付报告）。
确认授权后再用 --install --confirm-license 装进工程。

用法：
    python -X utf8 tools/build_slot_voice.py                # 生成试听
    python -X utf8 tools/build_slot_voice.py --install --confirm-license
"""
import argparse
import json
import math
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
AUDITION = ROOT / 'design/garden-guard/s5-fruit-v33/voice-audition'
TARGET = ROOT / 'game/assets/audio/s5/fruit_machine_v3/voice'

# 文本必须与真实玩法类型逐字对应，不添加任何引导语。
LINES = {
    'random_big': '随机大图！',
    'train': '开火车！',
    'small_triple': '小三元！',
    'large_triple': '大三元！',
    'super': '超级大奖！',
}
FILES = {
    'random_big': 'fruit_voice_random_big.wav',
    'train': 'fruit_voice_train.wav',
    'small_triple': 'fruit_voice_small_triple.wav',
    'large_triple': 'fruit_voice_big_triple.wav',
    'super': 'fruit_voice_super_jackpot.wav',
}
RATE = 22050
PITCH = 0.86          # 降调后音色更厚，也更像 90 年代机台喇叭
SPEECH_RATE = 3       # SAPI -10..10，先略快，降调后回到正常语速


def speak(text: str, destination: Path) -> None:
    """用系统 SAPI 合成一条普通话干声（仅制作期使用，运行时不需要）。"""
    script = (
        "import comtypes.client as cc, sys\n"
        "voice = cc.CreateObject('SAPI.SpVoice')\n"
        "stream = cc.CreateObject('SAPI.SpFileStream')\n"
        "stream.Format.Type = 22\n"
        "stream.Open(sys.argv[1], 3)\n"
        "voice.AudioOutputStream = stream\n"
        f"voice.Rate = {SPEECH_RATE}\n"
        "voice.Speak(sys.argv[2])\n"
        "stream.Close()\n"
    )
    subprocess.run([sys.executable, '-c', script, str(destination), text], check=True)


def read_wav(path: Path) -> np.ndarray:
    with wave.open(str(path), 'rb') as handle:
        assert handle.getnchannels() == 1 and handle.getsampwidth() == 2
        data = np.frombuffer(handle.readframes(handle.getnframes()), dtype='<i2')
    return data.astype(np.float64) / 32768.0


def trim(samples: np.ndarray) -> np.ndarray:
    envelope = np.abs(samples)
    threshold = max(0.012, envelope.max() * 0.04)
    loud = np.flatnonzero(envelope > threshold)
    if loud.size == 0:
        return samples
    return samples[max(0, loud[0] - 400):min(samples.size, loud[-1] + 1200)]


def pitch_down(samples: np.ndarray, ratio: float) -> np.ndarray:
    times = np.arange(int(samples.size / ratio)) * ratio
    return np.interp(times, np.arange(samples.size), samples)


def speaker(samples: np.ndarray) -> np.ndarray:
    """老式扬声器：砍掉低频与高频，补一点中频箱声，再轻度饱和。"""
    spectrum = np.fft.rfft(samples)
    freqs = np.fft.rfftfreq(samples.size, 1.0 / RATE)
    hull = np.ones_like(freqs)
    hull *= 1.0 / (1.0 + np.exp(-(freqs - 190.0) / 45.0))          # 低切
    hull *= 1.0 - 1.0 / (1.0 + np.exp(-(freqs - 3300.0) / 320.0))   # 高切
    hull *= 1.0 + 0.42 * np.exp(-((freqs - 1150.0) / 420.0) ** 2)   # 箱声
    shaped = np.fft.irfft(spectrum * hull, samples.size)
    shaped = np.tanh(shaped * 1.9) / math.tanh(1.9)
    # 一点机台铁皮反光，比混响更干、更像喇叭口。
    echo = np.zeros_like(shaped)
    tap = int(0.021 * RATE)
    echo[tap:] = shaped[:-tap] * 0.17
    return shaped + echo


def write_wav(path: Path, samples: np.ndarray) -> float:
    peak = np.abs(samples).max()
    if peak > 0:
        samples = samples / peak * 0.92
    fade = int(0.008 * RATE)
    samples[:fade] *= np.linspace(0.0, 1.0, fade)
    samples[-fade:] *= np.linspace(1.0, 0.0, fade)
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), 'wb') as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(np.clip(samples * 32767.0, -32768, 32767).astype('<i2').tobytes())
    return samples.size / RATE


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--install', action='store_true', help='把成品复制进工程资源目录')
    parser.add_argument('--confirm-license', action='store_true', help='确认已获得语音输出的商用授权')
    parser.add_argument('--out', default=str(AUDITION))
    args = parser.parse_args()
    if args.install and not args.confirm_license:
        raise SystemExit('安装到工程前必须先确认语音输出的商用授权：加 --confirm-license')
    output = Path(args.out)
    output.mkdir(parents=True, exist_ok=True)
    raw_dir = output / 'raw'
    raw_dir.mkdir(exist_ok=True)
    manifest = {}
    for kind, text in LINES.items():
        dry = raw_dir / (FILES[kind] + '.raw.wav')
        speak(text, dry)
        shaped = speaker(pitch_down(trim(read_wav(dry)), PITCH))
        length = write_wav(output / FILES[kind], shaped)
        manifest[kind] = {'text': text, 'file': FILES[kind], 'seconds': round(length, 3)}
        print('%-13s %-8s %.2fs' % (kind, text, length))
    (output / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent='\t'), encoding='utf8')
    if args.install:
        TARGET.mkdir(parents=True, exist_ok=True)
        for entry in manifest.values():
            (TARGET / entry['file']).write_bytes((output / entry['file']).read_bytes())
        (TARGET / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent='\t'), encoding='utf8')
        print('installed into', TARGET)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
