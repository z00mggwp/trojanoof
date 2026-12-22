"""Draws dist/window.json as a picture. This is not Studio: it reads the objects that
the plugin made and lays them out with the same few rules (lists, padding, wrapped text)."""
import json, sys
from PIL import Image, ImageDraw, ImageFont

Z = 2
FONT = sys.argv[1], sys.argv[2]
cache = {}


def font(o):
    key = ("Bold" in o.get("Font", ""), o["TextSize"])
    if key not in cache:
        cache[key] = ImageFont.truetype(FONT[key[0]], round(key[1] * Z * 0.86))
    return cache[key]


def wrap(o, w):
    f, lines, line = font(o), [], ""
    for word in o["Text"].split(" "):
        while f.getlength(word) > w * Z and len(word) > 1:
            n = next(i for i in range(len(word), 0, -1) if f.getlength(word[:i]) <= w * Z or i == 1)
            lines += [line] if line else []
            lines, line, word = lines + [word[:n]], "", word[n:]
        new = f"{line} {word}".strip()
        if line and f.getlength(new) > w * Z:
            lines, line = lines + [line], word
        else:
            line = new
    return lines + [line]


def place(o, x, y, w, d):
    """Draws `o` (when there is a `d`) and gives its size."""
    kids = {k["class"]: k for k in o["kids"] if k["class"].startswith("UI")}
    pad, row = kids.get("UIPadding", {}), kids.get("UIListLayout", {})
    left, top = pad.get("PaddingLeft", 0), pad.get("PaddingTop", 0)
    right, bottom = pad.get("PaddingRight", 0), pad.get("PaddingBottom", 0)
    size, auto = o["Size"], o.get("AutomaticSize", "None")
    ow, oh = size[0] * w + size[1], size[3]
    text = o["class"].startswith("Text") and o.get("Text")
    if text and auto == "X":
        ow = max(ow, font(o).getlength(text) / Z + left + right)
    lines = wrap(o, ow) if text and auto == "Y" else [text] if text else []
    lh = o.get("TextSize", 0)
    if auto == "Y" and text:
        oh = max(oh, len(lines) * lh)
    across = row.get("FillDirection") == "Horizontal"
    inside = [k for k in o["kids"] if not k["class"].startswith("UI")]
    inside.sort(key=lambda k: k.get("LayoutOrder", 0))
    sizes = [place(k, 0, 0, ow - left - right, None) for k in inside]
    if inside and auto == "Y":
        oh = sum(s[1] for s in sizes) + row.get("Padding", 0) * (len(inside) - 1) + top + bottom
    if d is None:
        return ow, oh
    if o.get("BackgroundTransparency", 0) < 1 and o["class"] != "ScrollingFrame":
        r = kids.get("UICorner", {}).get("CornerRadius", 0)
        d.rounded_rectangle([x * Z, y * Z, (x + ow) * Z - 1, (y + oh) * Z - 1], r * Z, fill=tuple(o["BackgroundColor3"]))
    ty = y + (oh - len(lines) * lh) / 2
    for i, line in enumerate(lines):
        middle = o.get("TextXAlignment") != "Left"
        d.text(((x + ow / 2 if middle else x) * Z, (ty + (i + 0.5) * lh) * Z), line, font=font(o), fill=tuple(o["TextColor3"]), anchor="mm" if middle else "lm")
    at = 0
    for k, s in zip(inside, sizes):
        if across:
            place(k, x + left + at, y + top + (oh - top - bottom - s[1]) / 2, ow - left - right, d)
        else:
            place(k, x + left, y + top + at, ow - left - right, d)
        at += (s[0] if across else s[1]) + row.get("Padding", 0)
    return ow, oh


W, H, GAP = 380, 620, 20
trees = json.load(open("dist/window.json"))
sheet = Image.new("RGB", ((len(trees) * (W + GAP) + GAP) * Z, (H + 2 * GAP) * Z), (120, 118, 126))
for i, t in enumerate(trees):
    one = Image.new("RGB", (W * Z, H * Z), tuple(t["BackgroundColor3"]))
    place({**t, "Size": [0, W, 0, H]}, 0, 0, W, ImageDraw.Draw(one))
    sheet.paste(one, ((GAP + i * (W + GAP)) * Z, GAP * Z))
sheet.save("dist/window.png")
