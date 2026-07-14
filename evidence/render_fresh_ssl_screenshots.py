from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import textwrap

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / "evidence"
OUT = ROOT / "assets" / "screenshots"
OUT.mkdir(parents=True, exist_ok=True)


def load_font(size=17):
    for candidate in [
        r"C:\Windows\Fonts\consola.ttf",
        r"C:\Windows\Fonts\CascadiaMono.ttf",
        r"C:\Windows\Fonts\cour.ttf",
    ]:
        path = Path(candidate)
        if path.exists():
            return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


MONO = load_font()
TITLE = load_font(20)


def render(name, title, body, max_lines=48, width_chars=100):
    lines = []
    for raw in body.replace("\t", "    ").splitlines():
        if len(raw) <= width_chars:
            lines.append(raw)
        else:
            lines.extend(textwrap.wrap(raw, width=width_chars, replace_whitespace=False, drop_whitespace=False))
    lines = lines[:max_lines]

    line_h = 23
    pad = 26
    header_h = 52
    width = 1320
    height = max(260, header_h + pad + line_h * len(lines) + pad)
    img = Image.new("RGB", (width, height), "#061621")
    draw = ImageDraw.Draw(img)
    draw.rectangle((0, 0, width, header_h), fill="#102027")
    draw.ellipse((22, 19, 36, 33), fill="#ff5f56")
    draw.ellipse((46, 19, 60, 33), fill="#ffbd2e")
    draw.ellipse((70, 19, 84, 33), fill="#27c93f")
    draw.text((104, 16), title, fill="#d8f5e4", font=TITLE)

    y = header_h + 18
    for line in lines:
        lower = line.lower()
        color = "#d8f5e4"
        if line.startswith("==="):
            color = "#00ed64"
        elif "expected" in lower or "succeed" in lower or "ok: 1" in lower or "active" in lower:
            color = "#7ef7a7"
        elif "important" in lower or "safety" in lower or "secret" in lower or "private key" in lower or "do not" in lower:
            color = "#ffd166"
        elif "fail" in lower or "error" in lower or "timeout" in lower or "rollback" in lower:
            color = "#ffb4a8"
        draw.text((pad, y), line, fill=color, font=MONO)
        y += line_h

    img.save(OUT / name)


files = [
    ("01-scope-and-target.png", "01 - Scope and target", "01-scope-and-target.txt", 48),
    ("02-precheck.png", "02 - Precheck", "02-precheck.txt", 48),
    ("03-create-server-tls.png", "03 - Create server TLS", "03-create-server-tls.txt", 52),
    ("04-create-client-cert.png", "04 - Create client certificate", "04-create-client-cert.txt", 50),
    ("05-mongod-config.png", "05 - mongod TLS config", "05-mongod-config.txt", 48),
    ("06-local-connectivity.png", "06 - Local connectivity", "06-local-connectivity.txt", 48),
    ("07-remote-connectivity.png", "07 - Remote connectivity", "07-remote-connectivity.txt", 50),
    ("08-compass-and-drivers.png", "08 - Compass and drivers", "08-compass-and-drivers.txt", 48),
    ("09-troubleshooting.png", "09 - Troubleshooting", "09-troubleshooting.txt", 50),
    ("10-final-checklist.png", "10 - Final checklist", "10-final-checklist.txt", 52),
    ("11-live-verification-results.png", "11 - Live verification results", "11-live-verification-results.txt", 52),
]

for image_name, title, text_name, max_lines in files:
    render(image_name, title, (EVIDENCE / text_name).read_text(encoding="utf-8"), max_lines=max_lines)



