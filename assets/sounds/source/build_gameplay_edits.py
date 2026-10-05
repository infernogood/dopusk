"""Prepare short printing and door clips from the supplied recordings (requires ffmpeg)."""
import subprocess
from pathlib import Path

sounds = Path(__file__).resolve().parents[1]


def edit(source, target, filters, complex_filter=False):
    subprocess.run([
        "ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
        "-i", str(sounds / source),
        "-filter_complex" if complex_filter else "-af", filters,
        "-acodec", "pcm_s16le", "-ar", "48000", str(sounds / target),
    ], check=True)


# Preserve a short start, a section of active printing, and the end of the mechanism.
# Fade each cut to avoid clicks without speeding up the printer.
filters = []
for i, (start, duration) in enumerate([(0.0, 0.35), (4.0, 1.05), (8.4, 0.60)]):
    filters.append(
        f"[0:a]atrim=start={start}:duration={duration},asetpts=PTS-STARTPTS,"
        f"afade=t=in:d=0.015,afade=t=out:st={duration - 0.015}:d=0.015[a{i}]")
filters.append("[a0][a1][a2]concat=n=3:v=0:a=1")
edit("desk/fax_printing.wav", "desk/fax_printing_short.wav", ";".join(filters), True)

# Match the default 0.85-second door animation while preserving pitch.
import wave
for action in ["open", "close"]:
    for variant in [1, 2]:
        source = f"elevator/door_{action}_{variant}.wav"
        with wave.open(str(sounds / source)) as audio:
            duration = audio.getnframes() / audio.getframerate()
        tempo = duration / 0.85
        stages = []
        while tempo > 2.0:
            stages.append("atempo=2.0")
            tempo /= 2.0
        stages.append(f"atempo={tempo:.9f}")
        stages.extend(["apad", "atrim=duration=0.85", "afade=t=in:d=0.01",
                       "afade=t=out:st=0.825:d=0.025"])
        edit(source, f"elevator/door_{action}_{variant}_short.wav", ",".join(stages))
print("Prepared 2-second printer clip and four 0.85-second door clips")
