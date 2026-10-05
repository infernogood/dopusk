"""Replaceable desk sound effects, generated with Python's standard library."""
import math
import random
import struct
import wave
from pathlib import Path

folder = Path(__file__).resolve().parent
rate = 22050
rng = random.Random(24)


def save(name, duration, sample):
    with wave.open(str(folder / name), "wb") as audio:
        audio.setnchannels(1)
        audio.setsampwidth(2)
        audio.setframerate(rate)
        audio.writeframes(b"".join(
            struct.pack("<h", round(max(-1, min(1, sample(i / rate))) * 32767))
            for i in range(int(duration * rate))))


last_noise = 0.0


def paper(t):
    global last_noise
    noise = rng.uniform(-1, 1)
    rustle = noise - last_noise * 0.7
    last_noise = noise
    envelope = math.sin(math.pi * t / 0.34) ** 2
    texture = 0.3 + 0.7 * abs(math.sin(math.tau * 17 * t))
    clip = 0.25 * math.exp(-max(0, t - 0.20) * 85) if t >= 0.20 else 0
    return 0.25 * rustle * envelope * texture + clip * noise


def clipboard(t):
    impact = math.exp(-t * 35)
    return impact * (0.38 * math.sin(math.tau * 155 * t) +
                     0.25 * rng.uniform(-1, 1))


def fax(t):
    click = 0.35 * math.exp(-t * 100) * rng.uniform(-1, 1)
    beep = 0.0
    if 0.035 <= t < 0.16:
        beep = 0.20 * math.sin(math.tau * 1100 * t) * math.sin(math.pi * (t - 0.035) / 0.125)
    return click + beep


save("paper_insert.wav", 0.34, paper)
save("clipboard_set_down.wav", 0.28, clipboard)
save("fax_press.wav", 0.22, fax)
print("Generated paper_insert.wav, clipboard_set_down.wav, fax_press.wav")
