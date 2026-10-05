"""Create replaceable phone sound placeholders using only Python's standard library."""
import math
import random
import struct
import wave
from pathlib import Path

folder = Path(__file__).resolve().parent
rate = 22050


def save(name, samples):
    with wave.open(str(folder / name), "wb") as audio:
        audio.setnchannels(1)
        audio.setsampwidth(2)
        audio.setframerate(rate)
        audio.writeframes(b"".join(struct.pack("<h", round(max(-1, min(1, x)) * 32767))
                                   for x in samples))


# Continuous 425 Hz free-line tone, with an exact number of cycles per loop.
save("idle_line.wav", [0.22 * math.sin(math.tau * 425 * i / rate) for i in range(rate)])
rng = random.Random(12)
samples = []
for i in range(int(rate * 0.32)):
    t = i / rate
    # Two damped impacts suggest the handset touching its cradle.
    value = 0.0
    for start, amplitude in [(0.0, 0.6), (0.10, 0.35)]:
        age = t - start
        if age >= 0:
            value += amplitude * math.exp(-age * 55) * (
                0.55 * rng.uniform(-1, 1) + 0.45 * math.sin(math.tau * 180 * age))
    samples.append(value)
save("hang_up.wav", samples)
print("Generated idle_line.wav and hang_up.wav")
