"""Build brand assets from the source logo: `python tools/make_assets.py <logo.png>`.
Needs Pillow. Outputs are committed, so CI does not run this."""
import math
import struct
import sys
import wave
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "app" / "assets" / "brand"


def logo(source: str) -> Image.Image:
    """Crop to the badge. The source is already transparent around it."""
    image = Image.open(source).convert("RGBA")
    box = image.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()
    image = image.crop(box)
    size = max(image.size)
    square = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    square.paste(image, ((size - image.width) // 2, (size - image.height) // 2))
    return square.resize((768, 768), Image.LANCZOS)


def alarm(path: Path) -> None:
    """Three rising radar pings, then silence."""
    rate, samples = 22050, []
    for pitch in (880, 1175, 1568):
        for i in range(int(rate * 0.22)):
            t = i / rate
            envelope = min(1.0, t * 80) * math.exp(-t * 9)
            samples.append(envelope * math.sin(2 * math.pi * pitch * t))
    samples += [0.0] * int(rate * 0.6)
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(rate)
        out.writeframes(b"".join(struct.pack("<h", int(s * 30000)) for s in samples))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    mark = logo(sys.argv[1])
    mark.save(OUT / "logo.png", optimize=True)
    mark.save(OUT / "icon.ico", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
    for name, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        mark.resize((size, size), Image.LANCZOS).save(OUT / f"ic_{name}.png", optimize=True)
    alarm(OUT / "radar_alarm.wav")
