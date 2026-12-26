"""Build brand assets from the source logo: `python tools/make_assets.py <logo.png>`.
The logo step needs Pillow; with no argument only the sounds are built. Outputs are committed, so CI does not run this."""
import math
import struct
import sys
import wave
from pathlib import Path


OUT = Path(__file__).resolve().parents[1] / "app" / "assets" / "brand"


def logo(source: str):
    """Crop to the badge. The source is already transparent around it."""
    from PIL import Image

    image = Image.open(source).convert("RGBA")
    box = image.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
    image = image.crop(box)
    size = max(image.size)
    square = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    square.paste(image, ((size - image.width) // 2, (size - image.height) // 2))
    return square.resize((768, 768), Image.LANCZOS)


RATE = 22050


def _tone(pitch, seconds: float, decay: float, harmonics=(1.0,)) -> list[float]:
    """`pitch` is a frequency in Hz, or a function of time returning one."""
    out, phase = [], 0.0
    for i in range(int(RATE * seconds)):
        t = i / RATE
        phase += 2 * math.pi * (pitch(t) if callable(pitch) else pitch) / RATE
        wave_value = sum(a * math.sin(phase * (n + 1)) for n, a in enumerate(harmonics)) / sum(harmonics)
        out.append(min(1.0, t * 80) * math.exp(-t * decay) * wave_value)
    return out


def _rest(seconds: float) -> list[float]:
    return [0.0] * int(RATE * seconds)


SOUNDS = {
    # Three rising radar pings.
    "radar_alarm": lambda: [s for p in (880, 1175, 1568) for s in _tone(p, 0.22, 9)] + _rest(0.6),
    # A long falling sonar ping and its echo.
    "sonar_alarm": lambda: _tone(lambda t: 1250 - 180 * t, 0.7, 4) +
                           [0.4 * s for s in _tone(1150, 0.5, 6)] + _rest(0.3),
    # Two-tone klaxon.
    "siren_alarm": lambda: [s for p in (740, 520) * 3 for s in _tone(p, 0.25, 1, (1.0, 0.5, 0.3))] + _rest(0.3),
    # Soft major chord, note by note.
    "chime_alarm": lambda: [s for p in (523, 659, 784, 1047) for s in _tone(p, 0.28, 5, (1.0, 0.25))] + _rest(0.7),
}


def alarm(path: Path, samples: list[float]) -> None:
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b"".join(struct.pack("<h", int(s * 30000)) for s in samples))


def sounds() -> None:
    for name, build in SOUNDS.items():
        alarm(OUT / f"{name}.wav", build())


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    sounds()
    if len(sys.argv) < 2:
        sys.exit(0)  # sounds only
    from PIL import Image

    mark = logo(sys.argv[1])
    mark.save(OUT / "logo.png", optimize=True)
    mark.save(OUT / "icon.ico", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
    for name, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        mark.resize((size, size), Image.LANCZOS).save(OUT / f"ic_{name}.png", optimize=True)
