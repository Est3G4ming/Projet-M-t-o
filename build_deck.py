#!/usr/bin/env python3
"""Rebuild 'Five Golden Rules - Rythme' as a funky, human deck.

Produces:
  - Five Golden Rules - Rythme.ppsx  (slideshow format, fonts embedded)
  - Five Golden Rules - Rythme.pdf   (rendered from the same design spec)

The PPTX is rebuilt from the original file (layouts/themes/transitions kept),
all slide shapes are replaced with a new design: real photos from the web,
tilted "polaroid" pictures, funky rounded typography (Fredoka) and sticker
badges. The PDF is rendered from the exact same layout spec with Pillow so
both formats match.
"""
import math
import os
import re
import shutil
import zipfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC_PPTSX = os.path.join(ROOT, "Five Golden Rules - Rythme.ppsx")
OUT_PPTSX = os.path.join(ROOT, "Five Golden Rules - Rythme.ppsx")
OUT_PDF = os.path.join(ROOT, "Five Golden Rules - Rythme.pdf")
IMG = os.path.join(ROOT, "assets", "images")
FONTS = os.path.join(ROOT, "assets", "fonts")
WORK = os.path.join(ROOT, ".build")

# ---------------------------------------------------------------- design ---
W_IN, H_IN = 13.3333, 7.5          # 16:9
DPI = 150                           # PDF render resolution
PW, PH = int(W_IN * DPI), int(H_IN * DPI)

LIME = "#C6F742"
DEEP = "#22103f"                    # deep purple base for grades

ACCENTS = {                         # per-rule accent colour
    1: "#FF5C9D", 2: "#FF8A3D", 3: "#27E0C4", 4: "#FFE45E", 5: "#8B5CF6",
}
STICKERS = {1: "REUSE IT!", 2: "REPAIR IT!", 3: "SHARE IT!", 4: "SORT IT!", 5: "SWAP IT!"}

RULES = [
    ["Give a", "second chance", "to your e-device."],
    ["Do", "IT maintenance", "to your e-device."],
    ["Allow others to take", "waste from waste", "collection centers for", "beneficial use."],
    ["Stop recycling", "in the", "wrong bin !"],
    ["Sell or buy", "second-hand", "e-devices in stores."],
]

# ---------------------------------------------------------------- images ----
def load(name):
    return Image.open(os.path.join(IMG, name)).convert("RGB")

def cover(im, w, h):
    """Center-crop to w:h and resize to w x h (cover)."""
    ratio = max(w / im.width, h / im.height)
    src = im.resize((int(im.width * ratio) + 1, int(im.height * ratio) + 1),
                    Image.LANCZOS)
    left = (src.width - w) // 2
    top = (src.height - h) // 2
    return src.crop((left, top, left + w, top + h))

def grade_bg(im, text_side="left", strength=0.55):
    """Dark, moody, funky grade: contrast/saturation, purple tint,
    side gradient for text legibility, vignette, film grain."""
    im = ImageEnhance.Contrast(im).enhance(1.12)
    im = ImageEnhance.Color(im).enhance(0.9)
    im = ImageEnhance.Brightness(im).enhance(0.92)
    w, h = im.size
    tint = Image.new("RGB", (w, h), (34, 16, 63))
    im = Image.blend(im, tint, 0.30)
    grad = Image.new("L", (w, h), 0)
    gd = ImageDraw.Draw(grad)
    if text_side == "left":
        gd.rectangle([0, 0, int(w * 0.30), h], fill=90)
        for i in range(int(w * 0.30)):
            gd.line([(i, 0), (i, h)], fill=int(90 * (1 - i / (w * 0.30))))
    else:
        gd.rectangle([int(w * 0.70), 0, w, h], fill=90)
        for i in range(int(w * 0.30)):
            gd.line([(w - i, 0), (w - i, h)], fill=int(90 * (1 - i / (w * 0.30))))
    black = Image.new("RGB", (w, h), (18, 8, 40))
    im = Image.composite(black, im, grad.point(lambda v: int(v * strength)))
    vig = Image.new("L", (w, h), 0)
    vd = ImageDraw.Draw(vig)
    vd.ellipse([-w * 0.25, -h * 0.35, w * 1.25, h * 1.35], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(w * 0.18))
    im = Image.composite(im, Image.new("RGB", (w, h), (10, 4, 22)),
                         vig.point(lambda v: int(255 - v)))
    noise = Image.frombytes("L", (256, 256), os.urandom(256 * 256)).resize((w, h))
    noise_rgb = Image.merge("RGB", (noise, noise, noise))
    im = Image.blend(im, noise_rgb, 0.045)
    return im

def grade_photo(im, bright=1.05, color=1.15, contrast=1.08):
    im = ImageEnhance.Brightness(im).enhance(bright)
    im = ImageEnhance.Color(im).enhance(color)
    im = ImageEnhance.Contrast(im).enhance(contrast)
    return im

def prep_images():
    os.makedirs(WORK, exist_ok=True)
    assets = {}
    specs = {
        1: ("s1_bg.jpg", None),
        2: ("s2_bg.jpg", "s2_hero.png"),
        3: ("s3_bg.jpg", "s3_hero.jpg"),
        4: ("s4_bg.jpg", "s4_hero.jpg"),
        5: ("s5_bg.jpg", "s5_hero.jpg"),
        6: ("s6_bg.jpg", "s6_hero.jpg"),
    }
    for n, (bg, hero) in specs.items():
        bg_im = grade_bg(cover(load(bg), 2400, 1350),
                         text_side=("left" if n in (1, 2, 4, 6) else "right"),
                         strength=0.55 if n > 1 else 0.62)
        p = os.path.join(WORK, f"bg{n}.jpg")
        bg_im.save(p, quality=90)
        assets[f"bg{n}"] = p
        if hero:
            hero_im = grade_photo(cover(load(hero), 1100, 1375))
            p = os.path.join(WORK, f"hero{n}.jpg")
            hero_im.save(p, quality=92)
            assets[f"hero{n}"] = p
    for i, src in enumerate(["s2_hero.png", "s3_hero.jpg", "s4_hero.jpg",
                             "s5_hero.jpg", "s6_hero.jpg"], 1):
        mini = grade_photo(cover(load(src), 700, 875))
        p = os.path.join(WORK, f"mini{i}.jpg")
        mini.save(p, quality=92)
        assets[f"mini{i}"] = p
    return assets

# --------------------------------------------------------------- pptx build -
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.enum.shapes import MSO_SHAPE
from pptx.oxml.ns import qn

def rgb(hexstr):
    h = hexstr.lstrip("#")
    return RGBColor(int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))

def _effect_el(parent, blur_pt, dist_pt, dir_deg, alpha_pct):
    el = parent.makeelement(qn('a:effectLst'), {})
    shdw = el.makeelement(qn('a:outerShdw'), {
        'blurRad': str(int(blur_pt * 12700)),
        'dist': str(int(dist_pt * 12700)),
        'dir': str(int(dir_deg * 60000)),
        'rotWithShape': '0',
    })
    clr = shdw.makeelement(qn('a:srgbClr'), {'val': '140828'})
    a = clr.makeelement(qn('a:alpha'), {'val': str(int(alpha_pct * 1000))})
    clr.append(a)
    shdw.append(clr)
    el.append(shdw)
    parent.append(el)
    return el

def shape_shadow(shape, blur_pt=8, dist_pt=4, dir_deg=90, alpha_pct=45):
    spPr = shape._element.spPr
    for old in spPr.findall(qn('a:effectLst')):
        spPr.remove(old)
    _effect_el(spPr, blur_pt, dist_pt, dir_deg, alpha_pct)

def run_shadow(run, blur_pt=5, dist_pt=2, dir_deg=90, alpha_pct=50):
    rPr = run._r.get_or_add_rPr()
    for old in rPr.findall(qn('a:effectLst')):
        rPr.remove(old)
    _effect_el(rPr, blur_pt, dist_pt, dir_deg, alpha_pct)

def clear_slide(slide):
    for shp in list(slide.shapes):
        shp._element.getparent().remove(shp._element)

def add_pic(slide, path, x, y, w, h, rot=0, shadow=True):
    pic = slide.shapes.add_picture(path, Inches(x), Inches(y), Inches(w), Inches(h))
    pic.rotation = rot
    if shadow:
        shape_shadow(pic, blur_pt=10, dist_pt=5, alpha_pct=40)
    return pic

def add_oval(slide, x, y, d, fill_hex, shadow=True):
    shp = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x), Inches(y), Inches(d), Inches(d))
    shp.fill.solid()
    shp.fill.fore_color.rgb = rgb(fill_hex)
    shp.line.fill.background()
    shp.shadow.inherit = False
    if shadow:
        shape_shadow(shp, blur_pt=7, dist_pt=3, alpha_pct=45)
    return shp

def add_star(slide, x, y, d, fill_hex, rot=0):
    shp = slide.shapes.add_shape(MSO_SHAPE.STAR_5_POINT, Inches(x), Inches(y), Inches(d), Inches(d))
    shp.fill.solid()
    shp.fill.fore_color.rgb = rgb(fill_hex)
    shp.line.fill.background()
    shp.rotation = rot
    shp.shadow.inherit = False
    return shp

def add_sticker(slide, x, y, w, h, text, fill_hex, rot=0):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    shp.fill.solid()
    shp.fill.fore_color.rgb = rgb(fill_hex)
    shp.line.color.rgb = rgb("#FFFFFF")
    shp.line.width = Pt(2.5)
    shp.rotation = rot
    shp.shadow.inherit = False
    shape_shadow(shp, blur_pt=6, dist_pt=2, alpha_pct=40)
    tf = shp.text_frame
    tf.word_wrap = False
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = text
    r.font.name = "Fredoka"
    r.font.size = Pt(15)
    r.font.bold = True
    r.font.color.rgb = rgb("#24103F")
    return shp

def add_textbox(slide, x, y, w, h, lines, align=PP_ALIGN.LEFT, rot=0,
                anchor=MSO_ANCHOR.TOP):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = False
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = anchor
    tb.rotation = rot
    for i, ln in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.line_spacing = ln.get("spacing", 1.1)
        r = p.add_run()
        r.text = ln["text"]
        f = r.font
        f.name = "Fredoka"
        f.size = Pt(ln["size"])
        f.bold = ln.get("bold", True)
        f.color.rgb = rgb(ln["color"])
        run_shadow(r, blur_pt=5, dist_pt=2, alpha_pct=50)
    return tb

def style_badge(oval, num):
    tf = oval.text_frame
    tf.word_wrap = False
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = num
    r.font.name = "Fredoka"
    r.font.size = Pt(28)
    r.font.bold = True
    r.font.color.rgb = rgb("#24103F")

def build_title_slide(slide, assets):
    add_pic(slide, assets["bg1"], 0, 0, W_IN, H_IN, rot=0, shadow=False)
    for (sx, sy, sd, sr, col) in [(0.55, 0.55, 0.30, 12, "#FFE45E"),
                                  (12.35, 0.85, 0.22, -18, "#FF5C9D"),
                                  (11.9, 0.35, 0.16, 24, "#C6F742"),
                                  (0.8, 6.4, 0.18, -15, "#27E0C4")]:
        add_star(slide, sx, sy, sd, col, rot=sr)
    add_textbox(slide, 0.85, 1.02, 11.6, 3.2, [
        {"text": "Five Golden", "size": 60, "bold": True, "color": "#F4F1FF"},
        {"text": "Rules to Fight", "size": 60, "bold": True, "color": "#F4F1FF"},
        {"text": "E-Waste", "size": 96, "bold": True, "color": LIME, "spacing": 1.0},
    ], rot=-1.6)
    add_sticker(slide, 10.35, 1.20, 2.55, 0.58, "STAY GROOVY", "#FF5C9D", rot=6)
    slots = 5
    total_w = (slots - 1) * 2.42 + 1.85
    x0 = (W_IN - total_w) / 2
    rotations = [-9, 7, -11, 8, -8]
    y_top = 4.82
    for i in range(slots):
        x = x0 + i * 2.42
        rot = rotations[i]
        add_pic(slide, assets[f"mini{i+1}"], x, y_top, 1.85, 2.31, rot=rot)
        oval = add_oval(slide, x + 0.37, y_top + 0.10, 0.52, ACCENTS[i + 1])
        style_badge(oval, str(i + 1))
        if i < slots - 1:
            add_star(slide, x + 2.05, y_top + 1.02, 0.17, "#FFE45E", rot=10 + i * 7)

def build_rule_slide(slide, n, assets):
    accent = ACCENTS[n + 1]
    text_right = (n + 1) in (3, 5)   # slides 3 and 5: text on the right
    add_pic(slide, assets[f"bg{n+2}"], 0, 0, W_IN, H_IN, rot=0, shadow=False)
    hero_w, hero_h = 3.7, 4.63
    border = 0.13
    total_w, total_h = hero_w + 2 * border, hero_h + 2 * border
    hero_rot = -7 if not text_right else 7
    if text_right:
        hx = 0.62
        tx, tw = 4.95, 7.9
        badge_x, sticker_x = 5.05, 5.05
    else:
        hx = W_IN - 0.62 - total_w
        tx, tw = 0.95, 7.6
        badge_x, sticker_x = 0.95, 0.95
    add_pic(slide, assets[f"hero{n+2}"], hx, 1.42, total_w, total_h, rot=hero_rot)
    oval = add_oval(slide, badge_x, 1.12, 1.0, accent)
    style_badge(oval, f"0{n+1}")
    lines = []
    for i, line in enumerate(RULES[n]):
        is_last = i == len(RULES[n]) - 1
        lines.append({"text": line, "size": 46 if is_last else 40,
                      "bold": True, "color": accent if is_last else "#FFFFFF",
                      "spacing": 1.12})
    ty = 2.42 if len(RULES[n]) <= 3 else 2.10
    add_textbox(slide, tx, ty, tw, 4.2, lines, rot=1.4 if not text_right else -1.4)
    add_sticker(slide, sticker_x, 5.62, 2.3, 0.55, STICKERS[n + 1], accent, rot=-6)
    for (sx, sy, sd, sr, col) in [(0.7, 6.6, 0.24, 18, "#FFE45E"),
                                  (12.6, 1.3, 0.20, -14, "#FFFFFF"),
                                  (12.4, 6.3, 0.16, 22, accent)]:
        add_star(slide, sx, sy, sd, col, rot=sr)

def build_pptx(assets, out_path):
    tmp_pptx = os.path.join(WORK, "base.pptx")
    os.makedirs(WORK, exist_ok=True)
    with zipfile.ZipFile(SRC_PPTSX) as z:
        z.extractall(os.path.join(WORK, "orig"))
    ct = os.path.join(WORK, "orig", "[Content_Types].xml")
    s = open(ct, encoding="utf-8").read()
    s = s.replace("presentationml.slideshow.main+xml", "presentationml.presentation.main+xml")
    open(ct, "w", encoding="utf-8").write(s)
    with zipfile.ZipFile(tmp_pptx, "w", zipfile.ZIP_DEFLATED) as z:
        for base, _, files in os.walk(os.path.join(WORK, "orig")):
            for f in files:
                full = os.path.join(base, f)
                rel = os.path.relpath(full, os.path.join(WORK, "orig"))
                z.write(full, rel)
    prs = Presentation(tmp_pptx)
    slides = list(prs.slides)
    for idx, slide in enumerate(slides):
        clear_slide(slide)
        if idx == 0:
            build_title_slide(slide, assets)
        else:
            build_rule_slide(slide, idx - 1, assets)
    prs.save(out_path)

def make_ppsx(pptx_path, out_path):
    """Embed Fredoka + convert presentation content type back to slideshow."""
    font_reg = os.path.join(FONTS, "Fredoka-400.ttf")
    font_bold = os.path.join(FONTS, "Fredoka-700.ttf")
    with zipfile.ZipFile(pptx_path) as zin:
        names = zin.namelist()
        data = {n: zin.read(n) for n in names}
    ct = data["[Content_Types].xml"].decode("utf-8")
    if "presentationml.slideshow.main+xml" not in ct:
        ct = ct.replace("presentationml.presentation.main+xml",
                        "presentationml.slideshow.main+xml")
    if "font1.fntdata" not in ct:
        ct = ct.replace("</Types>",
                        '<Override PartName="/ppt/fonts/font1.fntdata" '
                        'ContentType="application/x-fontdata"/>'
                        '<Override PartName="/ppt/fonts/font2.fntdata" '
                        'ContentType="application/x-fontdata"/></Types>')
    data["[Content_Types].xml"] = ct.encode("utf-8")
    data["ppt/fonts/font1.fntdata"] = open(font_reg, "rb").read()
    data["ppt/fonts/font2.fntdata"] = open(font_bold, "rb").read()
    rels = data["ppt/_rels/presentation.xml.rels"].decode("utf-8")
    ids = [int(m) for m in re.findall(r'Id="rId(\d+)"', rels)]
    new_id = max(ids) + 1
    rels = rels.replace("</Relationships>",
                        f'<Relationship Id="rId{new_id}" '
                        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/font" '
                        'Target="fonts/font1.fntdata"/>'
                        f'<Relationship Id="rId{new_id+1}" '
                        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/font" '
                        'Target="fonts/font2.fntdata"/></Relationships>')
    data["ppt/_rels/presentation.xml.rels"] = rels.encode("utf-8")
    pres = data["ppt/presentation.xml"].decode("utf-8")
    efl = (f'<p:embeddedFontLst><p:embeddedFont>'
           f'<p:font typeface="Fredoka" pitchFamily="34" charset="0"/>'
           f'<p:regular r:id="rId{new_id}"/>'
           f'<p:bold r:id="rId{new_id+1}"/>'
           f'</p:embeddedFont></p:embeddedFontLst>')
    if "<p:defaultTextStyle>" in pres:
        pres = pres.replace("<p:defaultTextStyle>", efl + "<p:defaultTextStyle>", 1)
    else:
        pres = pres.replace("</p:presentation>", efl + "</p:presentation>", 1)
    data["ppt/presentation.xml"] = pres.encode("utf-8")
    font_parts = ("ppt/fonts/font1.fntdata", "ppt/fonts/font2.fntdata")
    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as z:
        for n in names:
            if n not in font_parts:
                z.writestr(n, data[n])
        for f in font_parts:
            z.writestr(f, data[f])

# ------------------------------------------------------------------ pdf ----
def font(weight, size_pt):
    return ImageFont.truetype(os.path.join(FONTS, f"Fredoka-{weight}.ttf"),
                              int(round(size_pt * DPI / 72)))

def px(v):
    return int(round(v * DPI))

def rgbc(hexstr):
    h = hexstr.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))

def draw_star(d, cx, cy, r, color):
    pts = []
    for k in range(10):
        ang = -math.pi / 2 + k * math.pi / 5
        rad = r if k % 2 == 0 else r * 0.42
        pts.append((cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
    d.polygon(pts, fill=color)

def text_layer(lines, align="left", pad=28):
    """Render multi-line text to a transparent layer sized to content."""
    d0 = ImageDraw.Draw(Image.new("RGBA", (8, 8)))
    widths, hs = [], []
    for ln in lines:
        f = font(ln["weight"], ln["size"])
        widths.append(d0.textlength(ln["text"], font=f))
        ascent, descent = f.getmetrics()
        hs.append(int(ascent + descent + ln["size"] * DPI / 72 * 0.16))
    box_w = max(widths) if widths else 0
    W = int(box_w + 2 * pad)
    H = int(sum(hs) + 2 * pad)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    y = pad
    for ln, w in zip(lines, widths):
        f = font(ln["weight"], ln["size"])
        if align == "left":
            x = pad
        elif align == "center":
            x = pad + (box_w - w) / 2
        else:
            x = pad + (box_w - w)
        d.text((x, y), ln["text"], font=f, fill=rgbc(ln["color"]) + (255,))
        y += hs[lines.index(ln)] + int(ln["size"] * DPI / 72 * 0.12)
    return layer, box_w, sum(hs)

def paste_rotated(canvas, layer, cx, cy, rot):
    rot_layer = layer.rotate(rot, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(rot_layer, (int(cx - rot_layer.width / 2),
                                       int(cy - rot_layer.height / 2)))

def text_shadow(canvas, layer, cx, cy, rot, rgb_col=(15, 7, 33), blur=6, off=3):
    alpha = layer.split()[3]
    sh = Image.new("RGBA", layer.size, rgb_col + (255,))
    sh.putalpha(alpha.point(lambda v: int(v * 0.85)))
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    paste_rotated(canvas, sh, cx + off, cy + off, rot)

def polaroid(assets, name, total_w_px, total_h_px, border_px, rot):
    """Rotated polaroid image with white frame + soft drop shadow."""
    img = Image.open(assets[name]).convert("RGB")
    if img.width > 1000:
        img = img.resize((1000, int(1000 * img.height / img.width)), Image.LANCZOS)
    frame = Image.new("RGBA", (img.width + 2 * border_px, img.height + 2 * border_px),
                      (255, 255, 255, 255))
    frame.paste(img, (border_px, border_px))
    # drop shadow on a transparent canvas, then rotate everything together
    sh = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([3, 5, frame.width - 3, frame.height - 3],
                                         radius=12, fill=(18, 8, 36, 135))
    sh = sh.filter(ImageFilter.GaussianBlur(7))
    out = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    out.alpha_composite(sh, (6, 9))
    out.alpha_composite(frame)
    out = out.rotate(-rot, resample=Image.BICUBIC, expand=True)
    return out.resize((total_w_px, total_h_px), Image.LANCZOS)

def paste_star(page, cx, cy, r, rot, color):
    h = color.lstrip("#")
    rgbc = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
    pad = int(r * 1.5)
    layer = Image.new("RGBA", (2 * pad, 2 * pad), (0, 0, 0, 0))
    draw_star(ImageDraw.Draw(layer), pad, pad, r, rgbc + (255,))
    layer = layer.rotate(rot, resample=Image.BICUBIC, expand=True)
    page.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))

def draw_sticker(page, x, y, w, h, text, fill, rot=0):
    hx = fill.lstrip("#")
    fillc = (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))
    margin = 12
    layer = Image.new("RGBA", (int(w) + 2 * margin, int(h) + 2 * margin), (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle([margin, margin, margin + w, margin + h],
                                            radius=int(h * 0.38), fill=fillc + (255,),
                                            outline=(255, 255, 255, 255), width=3)
    f = font(700, 15)
    tw = ImageDraw.Draw(layer).textlength(text, font=f)
    ImageDraw.Draw(layer).text((margin + (w - tw) / 2, margin + (h - f.size) / 2 - 2),
                               text, font=f, fill=(36, 16, 63, 255))
    layer = layer.rotate(rot, resample=Image.BICUBIC, expand=True)
    page.alpha_composite(layer, (int(x + w / 2 - layer.width / 2),
                                 int(y + h / 2 - layer.height / 2)))

def paste_badge(page, cx, cy, r, num, fill, rot=0):
    hx = fill.lstrip("#")
    fillc = (int(hx[0:2], 16), int(hx[2:4], 16), int(hx[4:6], 16))
    pad = int(r * 1.4)
    layer = Image.new("RGBA", (2 * pad, 2 * pad), (0, 0, 0, 0))
    ImageDraw.Draw(layer).ellipse([pad - r, pad - r, pad + r, pad + r],
                                  fill=fillc + (255,))
    f = font(700, 28)
    tw = ImageDraw.Draw(layer).textlength(num, font=f)
    ImageDraw.Draw(layer).text((pad - tw / 2, pad - f.size / 2 - 2),
                               num, font=f, fill=(36, 16, 63, 255))
    layer = layer.rotate(rot, resample=Image.BICUBIC, expand=True)
    page.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))

def render_pdf(assets, out_path):
    pages = []
    # ---------------- title slide ----------------
    page = Image.open(assets["bg1"]).convert("RGB").resize((PW, PH), Image.LANCZOS).convert("RGBA")
    for (sx, sy, sd, sr, col) in [(0.55, 0.55, 0.30, 12, "#FFE45E"),
                                  (12.35, 0.85, 0.22, -18, "#FF5C9D"),
                                  (11.9, 0.35, 0.16, 24, "#C6F742"),
                                  (0.8, 6.4, 0.18, -15, "#27E0C4")]:
        paste_star(page, px(sx) + px(sd) / 2, px(sy) + px(sd) / 2,
                   px(sd) / 2, sr, col)
    lines = [
        {"text": "Five Golden", "size": 60, "weight": 700, "color": "#F4F1FF"},
        {"text": "Rules to Fight", "size": 60, "weight": 700, "color": "#F4F1FF"},
        {"text": "E-Waste", "size": 96, "weight": 700, "color": LIME},
    ]
    layer, _, _ = text_layer(lines, "left")
    tx, ty = px(0.85), px(1.02)
    rot = -1.6
    cx, cy = tx + layer.width / 2, ty + layer.height / 2
    text_shadow(page, layer, cx, cy, rot)
    paste_rotated(page, layer, cx, cy, rot)
    draw_sticker(page, px(10.35), px(1.20), px(2.55), px(0.58), "STAY GROOVY", "#FF5C9D", rot=6)
    rotations = [-9, 7, -11, 8, -8]
    total_w = (5 - 1) * 2.42 + 1.85
    x0 = (W_IN - total_w) / 2
    y_top = 4.82
    for i in range(5):
        x = x0 + i * 2.42
        rot = rotations[i]
        pol = polaroid(assets, f"mini{i+1}", px(1.85), px(2.31), px(0.13), rot)
        cx, cy = px(x) + px(0.925), px(y_top) + px(1.155)
        page.alpha_composite(pol, (int(cx - pol.width / 2), int(cy - pol.height / 2)))
        # number circle on the polaroid
        bcx, bcy = px(x) + px(0.37 + 0.26), px(y_top) + px(0.10 + 0.26)
        paste_badge(page, bcx, bcy, px(0.26), str(i + 1), ACCENTS[i + 1], rot=rot)
        if i < 4:
            paste_star(page, px(x + 2.135), px(y_top) + px(1.02) + px(0.085),
                       px(0.085), 10 + i * 7, "#FFE45E")
    pages.append(page.convert("RGB"))

    # ---------------- rule slides ----------------
    for n in range(5):
        page = Image.open(assets[f"bg{n+2}"]).convert("RGB").resize((PW, PH), Image.LANCZOS).convert("RGBA")
        accent = ACCENTS[n + 1]
        text_right = (n + 1) in (3, 5)
        hero_rot = -7 if not text_right else 7
        pol = polaroid(assets, f"hero{n+2}", px(3.96), px(4.89), px(0.13), hero_rot)
        if text_right:
            hx, hy = px(0.62), px(1.42)
        else:
            hx, hy = px(W_IN - 0.62 - 3.96), px(1.42)
        page.alpha_composite(pol, (hx, hy))
        bx, by = (px(5.05), px(1.12)) if text_right else (px(0.95), px(1.12))
        bd = px(1.0)
        ImageDraw.Draw(page).ellipse([bx, by, bx + bd, by + bd], fill=rgbc(accent) + (255,))
        f = font(700, 28)
        num = f"0{n+1}"
        tw = ImageDraw.Draw(page).textlength(num, font=f)
        ImageDraw.Draw(page).text((bx + (bd - tw) / 2, by + (bd - f.size) / 2 - 2),
                                  num, font=f, fill=(36, 16, 63, 255))
        lines = []
        for i, line in enumerate(RULES[n]):
            is_last = i == len(RULES[n]) - 1
            lines.append({"text": line, "size": 46 if is_last else 40,
                          "weight": 700, "color": accent if is_last else "#FFFFFF"})
        layer, _, _ = text_layer(lines, "left")
        ty = px(2.42 if len(RULES[n]) <= 3 else 2.10)
        tx = px(4.95) if text_right else px(0.95)
        rot = 1.4 if not text_right else -1.4
        cx, cy = tx + layer.width / 2, ty + layer.height / 2
        text_shadow(page, layer, cx, cy, rot)
        paste_rotated(page, layer, cx, cy, rot)
        draw_sticker(page, px(5.05) if text_right else px(0.95), px(5.62),
                     px(2.3), px(0.55), STICKERS[n + 1], accent, rot=-6)
        for (sx2, sy2, sd, sr, col) in [(0.7, 6.6, 0.24, 18, "#FFE45E"),
                                        (12.6, 1.3, 0.20, -14, "#FFFFFF"),
                                        (12.4, 6.3, 0.16, 22, accent)]:
            paste_star(page, px(sx2) + px(sd) / 2, px(sy2) + px(sd) / 2,
                       px(sd) / 2, sr, col)
        pages.append(page.convert("RGB"))

    pages[0].save(out_path, "PDF", resolution=DPI,
                  save_all=True, append_images=pages[1:])

def main():
    shutil.rmtree(WORK, ignore_errors=True)
    assets = prep_images()
    pptx_tmp = os.path.join(WORK, "deck.pptx")
    build_pptx(assets, pptx_tmp)
    make_ppsx(pptx_tmp, OUT_PPTSX)
    render_pdf(assets, OUT_PDF)
    print("Wrote", OUT_PPTSX)
    print("Wrote", OUT_PDF)

if __name__ == "__main__":
    main()
