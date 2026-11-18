"""Reproduce retained original audio; imports no old game art or rules."""
import math
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "research/shared-assets/audio"


def main():
    audio = OUTPUT
    audio.mkdir(parents=True, exist_ok=True)
    notes = {'click': [660], 'sow': [440, 554], 'water': [740, 880], 'harvest': [523, 659, 784], 'care': [659, 784, 988], 'guard': [330, 392], 'order': [523, 659, 784, 1047], 'night': [523, 392, 330], 'raid': [220, 196, 165]}
    for name, melody in notes.items():
        samples = []
        duration = 0.10
        for freq in melody:
            for i in range(int(22050 * duration)):
                t = i / 22050
                envelope = math.sin(math.pi * t / duration) ** 2 * math.exp(-t * 12)
                samples.append(int(9500 * envelope * (math.sin(2 * math.pi * freq * t) + 0.15 * math.sin(4 * math.pi * freq * t))))
        with wave.open(str(audio / f'{name}.wav'), 'wb') as wav:
            wav.setparams((1, 2, 22050, 0, 'NONE', 'not compressed'))
            wav.writeframes(struct.pack('<' + 'h' * len(samples), *samples))
    # Quiet 16-second pentatonic bell loop.
    melody = [523, 0, 659, 0, 784, 659, 587, 0, 440, 0, 523, 0, 659, 587, 523, 0,
              392, 0, 523, 587, 659, 0, 784, 0, 659, 0, 587, 0, 523, 0, 0, 0]
    samples = []
    for freq in melody:
        for i in range(11025):
            t = i / 22050
            env = min(1, t * 40) * math.exp(-t * 8)
            samples.append(int(2600 * env * math.sin(2 * math.pi * freq * t)))
    with wave.open(str(audio / 'garden_loop.wav'), 'wb') as wav:
        wav.setparams((1, 2, 22050, 0, 'NONE', 'not compressed'))
        wav.writeframes(struct.pack('<' + 'h' * len(samples), *samples))
    print("Prepared 9 original effects and garden_loop.wav; no gameplay or artwork imported.")


if __name__ == "__main__":
    main()
