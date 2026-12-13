"""Builds the framed store screenshots and the feature graphic.

The raw app screenshots in raw/<locale>/<n>.png come from the demo start in
demo_main.dart. Each is put into a phone frame on a teal background with a
headline and a subline, and written to
fastlane/metadata/android/<locale>/images/phoneScreenshots/EN_1.png, EN_2.png,
... (DE_1.png, ... for de-DE). The 1024x500 feature graphic goes to
fastlane/metadata/android/<locale>/images/featureGraphic.png.
F-Droid reads them from there, and the same files are uploaded to Google Play.
Same layout as EmberSpark's store screenshots, in Teili's colours.

Usage: python tool/store_screenshots/make.py
Needs Pillow and the Segoe UI fonts that ship with Windows.
"""

import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FONTS = Path("C:/Windows/Fonts")
ICON = ROOT / "fastlane/metadata/android/en-US/images/icon.png"

W, H = 1080, 1920  # 9:16, the size Google Play recommends
BG_TOP = (10, 44, 42)
BG_BOTTOM = (6, 16, 18)
ACCENT = (100, 226, 206)
GLOW = (20, 150, 136)
TEXT = (242, 250, 248)
SUBTEXT = (176, 214, 206)

# Per output slide: (raw screenshot number, headline, subline). A "*part*" of
# the headline is drawn in the accent colour. No em-dashes in copy.
SLIDES = {
    "en-US": [
        (1, "Split bills, *no server*", "Groups live only on your friends' phones"),
        (2, "Every bill, *day by day*", "Who paid what, at a glance"),
        (3, "Split *your way*", "Equally or by percentage, in any currency"),
        (4, "Settle up in *few payments*", "Teili works out who pays whom"),
        (5, "Invite with a *QR code*", "No account, no email, no phone number"),
        (6, "Sync *your way*", "Over Wi-Fi or encrypted Nostr relays"),
    ],
    "de-DE": [
        (1, "Kosten teilen, *ohne Server*", "Gruppen liegen nur auf den Handys deiner Leute"),
        (2, "Jede Rechnung, *Tag für Tag*", "Wer hat was bezahlt, auf einen Blick"),
        (3, "Teilen, *wie es passt*", "Gleichmäßig oder nach Prozent, in jeder Währung"),
        (4, "Mit *wenigen Zahlungen* quitt", "Teili rechnet aus, wer wem was zahlt"),
        (5, "Einladen per *QR-Code*", "Kein Konto, keine E-Mail, keine Telefonnummer"),
        (6, "Sync, *wie du willst*", "Über WLAN oder verschlüsselte Nostr-Relays"),
    ],
}

# Feature graphic: (tagline, line below it).
FEATURE = {
    "en-US": ("Private bill splitting", "No account. No server. Just your phones."),
    "de-DE": ("Kosten privat teilen", "Kein Konto. Kein Server. Nur eure Handys."),
}


def app_icon(size):
    """The launcher icon with rounded corners, as on the home screen."""
    icon = Image.open(ICON).convert("RGBA").resize((size, size), Image.LANCZOS)
    icon.putalpha(rounded_mask((size, size), round(size * 0.22)))
    return icon


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def background(seed, w=W, h=H, glow_at=None, glow_size=(520, 620)):
    img = Image.new("RGB", (w, h))
    px = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        px.line(
            [(0, y), (w, y)],
            fill=tuple(round(a + (b - a) * t) for a, b in zip(BG_TOP, BG_BOTTOM)),
        )

    # Soft teal glow behind the phone, moving a little from slide to slide.
    rnd = random.Random(seed)
    glow = Image.new("L", (w, h), 0)
    g = ImageDraw.Draw(glow)
    cx, cy = glow_at or (w // 2 + rnd.randint(-160, 160), 1150 + rnd.randint(-120, 120))
    gw, gh = glow_size
    g.ellipse([cx - gw, cy - gh, cx + gw, cy + gh], fill=120)
    glow = glow.filter(ImageFilter.GaussianBlur(min(w, h) // 5))
    img = Image.composite(Image.new("RGB", (w, h), GLOW), img, glow)

    # Floating dots, like coins being shared out.
    dots = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    s = ImageDraw.Draw(dots)
    for _ in range(round(70 * w * h / (W * H)) + 10):
        x, y = rnd.randint(0, w), rnd.randint(int(h * 0.17), h)
        r = rnd.choice([2, 2, 3, 3, 4, 6])
        a = rnd.randint(50, 170)
        s.ellipse([x - r, y - r, x + r, y + r], fill=ACCENT + (a,))
    dots = Image.alpha_composite(
        dots.filter(ImageFilter.GaussianBlur(6)), dots.filter(ImageFilter.GaussianBlur(1))
    )
    return Image.alpha_composite(img.convert("RGBA"), dots)


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius, fill=255)
    return m


def phone(shot, screen_h):
    """The screenshot in a slim dark phone body with a punch-hole camera."""
    shot = shot.convert("RGB")
    # Drop the gesture navigation bar at the bottom.
    shot = shot.crop((0, 0, shot.width, shot.height - 72))
    screen_w = round(shot.width * screen_h / shot.height)
    screen = shot.resize((screen_w, screen_h), Image.LANCZOS)
    bezel, radius = 18, 70
    pw, ph = screen_w + 2 * bezel, screen_h + 2 * bezel

    body = Image.new("RGBA", (pw + 8, ph), (0, 0, 0, 0))
    d = ImageDraw.Draw(body)
    # Side buttons on the right edge.
    d.rounded_rectangle([pw - 4, 260, pw + 6, 380], 4, fill=(52, 58, 58))
    d.rounded_rectangle([pw - 4, 430, pw + 6, 500], 4, fill=(52, 58, 58))
    d.rounded_rectangle([0, 0, pw - 1, ph - 1], radius, fill=(20, 24, 26))
    d.rounded_rectangle([2, 2, pw - 3, ph - 3], radius - 2, outline=(70, 80, 80), width=3)

    body.paste(screen, (bezel, bezel), rounded_mask(screen.size, radius - bezel))
    cam = pw // 2
    d.ellipse([cam - 13, bezel + 18, cam + 13, bezel + 44], fill=(8, 8, 10))
    d.ellipse([cam - 5, bezel + 26, cam + 1, bezel + 32], fill=(40, 52, 60))
    return body


def draw_headline(canvas, text, y):
    d = ImageDraw.Draw(canvas)
    # Shrink a long headline to keep it on one line, so every phone sits at
    # the same height; only wrap when even the smallest size doesn't fit.
    for size in range(74, 55, -2):
        f = font("seguibl.ttf", size)
        if d.textlength(text.replace("*", ""), font=f) <= W - 120:
            break
    words = []  # (word, colour)
    for i, chunk in enumerate(text.split("*")):
        words += [(w, ACCENT if i % 2 else TEXT) for w in chunk.split(" ") if w]

    lines, line = [], []
    for w in words:
        trial = line + [w]
        if line and d.textlength(" ".join(x for x, _ in trial), font=f) > W - 120:
            lines.append(line)
            line = [w]
        else:
            line = trial
    lines.append(line)

    for ln in lines:
        total = d.textlength(" ".join(x for x, _ in ln), font=f)
        x = (W - total) / 2
        for i, (w, c) in enumerate(ln):
            word = w + (" " if i < len(ln) - 1 else "")
            d.text((x, y), word, font=f, fill=c)
            x += d.textlength(word, font=f)
        y += 92
    return y


def make(locale, slide, raw, headline, subline):
    canvas = background(seed=slide * 7 + 3)
    d = ImageDraw.Draw(canvas)

    icon = app_icon(64)
    brand = font("seguisb.ttf", 34)
    label = "Teili"
    bw = 64 + 14 + d.textlength(label, font=brand)
    bx = round((W - bw) / 2)
    canvas.alpha_composite(icon, (bx, 72))
    d.text((bx + 78, 84), label, font=brand, fill=SUBTEXT)

    y = draw_headline(canvas, headline, 176)
    sub = font("segoeui.ttf", 38)
    d.text((W / 2, y + 16), subline, font=sub, fill=SUBTEXT, anchor="ma")

    top = y + 110
    body = phone(Image.open(HERE / "raw" / locale / f"{raw}.png"), H - top - 70 - 36)
    px = (W - body.width) // 2

    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [px + 10, top + 34, px + body.width - 2, top + body.height + 30], 80, fill=(0, 0, 0, 190)
    )
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(34)))
    canvas.alpha_composite(body, (px, top))

    lang = locale.split("-")[0].upper()
    out = ROOT / f"fastlane/metadata/android/{locale}/images/phoneScreenshots/{lang}_{slide}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, optimize=True)
    return out


def feature_graphic(locale, tagline, line):
    fw, fh = 1024, 500
    canvas = background(seed=11, w=fw, h=fh, glow_at=(250, 250), glow_size=(300, 300))
    d = ImageDraw.Draw(canvas)

    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([96, 124, 376, 404], 62, fill=(0, 0, 0, 170))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(24)))
    canvas.alpha_composite(app_icon(280), (90, 110))

    x = 440
    d.text((x, 112), "Teili", font=font("seguibl.ttf", 120), fill=TEXT)
    d.text((x, 272), tagline, font=font("seguisb.ttf", 46), fill=ACCENT)
    d.text((x, 342), line, font=font("segoeui.ttf", 28), fill=SUBTEXT)

    out = ROOT / f"fastlane/metadata/android/{locale}/images/featureGraphic.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, optimize=True)
    return out


if __name__ == "__main__":
    for locale, slides in SLIDES.items():
        for slide, (raw, headline, subline) in enumerate(slides, start=1):
            print(make(locale, slide, raw, headline, subline).relative_to(ROOT))
        print(feature_graphic(locale, *FEATURE[locale]).relative_to(ROOT))
