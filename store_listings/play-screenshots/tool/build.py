"""Renders the Play screenshots and feature graphic per language.

A local copy of the layout in the design artifact ("Pourfect Play Store
Screenshots"): caption, phone frame, sticker, sunburst. Headless Chrome renders
each at 360x640 CSS px, device scale 3 -> 1080x1920.

  python -I build.py                 (all languages)
  python -I build.py ja-JP en-US     (some)
"""
import json, os, subprocess, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', 'artifact-files', '3d0b5f5e-6bec-4f05-bdec-182b36b18093', 'project', 'uploads')
OUT = os.path.join(HERE, 'out')
CHROME = r'C:\Program Files\Google\Chrome\Application\chrome.exe'

IMGS = ['01_home', '02_gameplay_held', '03_win_moment', '04_win_result',
        '05_journey', '07_daily_done', '08_rankings_today', '11_settings']
NAMES = ['relax', 'pour', 'sorted', 'perfect', 'journey', 'daily', 'rankings', 'accessible']
W, D = 'rgba(255,255,255,.2)', 'rgba(31,26,51,.09)'
STYLE = [  # bg, dot, ray, head, sub, stickerBg, stickerTop, rot
    ('#ff5a36', 'rgba(31,26,51,.14)', 'rgba(255,194,51,.28)', '#ffffff', '#ffffff', '#ffc233', 150, -2),
    ('#fff3df', D, 'rgba(255,194,51,.22)', '#ff5a36', '#1f1a33', '#22c3a6', 250, 2),
    ('#ffc233', D, 'rgba(255,255,255,.3)', '#ffffff', '#1f1a33', '#22c3a6', 110, -2),
    ('#3d8bff', W, 'rgba(255,255,255,.12)', '#ffc233', '#ffffff', '#ffc233', 150, 2),
    ('#22c3a6', D, 'rgba(255,255,255,.18)', '#ffffff', '#1f1a33', '#ffffff', 280, -2),
    ('#ff5f8f', D, 'rgba(255,255,255,.18)', '#ffffff', '#1f1a33', '#ffc233', 120, 2),
    ('#a78bfa', D, 'rgba(255,255,255,.18)', '#ffffff', '#1f1a33', '#ffc233', 140, -2),
    ('#fff3df', D, 'rgba(167,139,250,.2)', '#ff5a36', '#1f1a33', '#9be15d', 120, 2),
]

FONTS = ('https://fonts.googleapis.com/css2?family=Bagel+Fat+One&family=Outfit:wght@500;600;700;800'
         '&family=Rubik:wght@700;800;900&family=M+PLUS+Rounded+1c:wght@800;900&family=Jua'
         '&family=Noto+Sans+JP:wght@700;900&family=Noto+Sans+KR:wght@700;900'
         '&family=Noto+Sans+SC:wght@700;900&family=Noto+Sans+TC:wght@700;900&display=block')


def stacks(lang):
    """(title font, body font, title size factor) per script."""
    if lang.startswith('ja'):
        return "'M PLUS Rounded 1c','Noto Sans JP',sans-serif", "'Noto Sans JP',sans-serif", 0.78
    if lang.startswith('ko'):
        return "'Jua','Noto Sans KR',sans-serif", "'Noto Sans KR',sans-serif", 0.86
    if lang == 'zh-CN':
        return "'Noto Sans SC',sans-serif", "'Noto Sans SC',sans-serif", 0.78
    if lang.startswith('zh'):
        return "'Noto Sans TC',sans-serif", "'Noto Sans TC',sans-serif", 0.78
    if lang.startswith('tr'):
        # Bagel Fat One has no ı ş ğ İ: a fallback per LETTER looked patched.
        return "'Rubik',sans-serif", "'Outfit','Rubik',sans-serif", 0.95
    # Latin and Cyrillic: Bagel Fat One, with Rubik for what it lacks.
    return "'Bagel Fat One','Rubik',sans-serif", "'Outfit','Rubik',sans-serif", 1.0


def masked_settings():
    """The settings capture shows part of a real email address. Cover it."""
    src = os.path.join(SRC, '11_settings.png')
    dst = os.path.join(HERE, '11_settings_masked.png')
    im = Image.open(src).convert('RGB')
    ImageDraw.Draw(im).rectangle((262, 392, 668, 445), fill=(167, 139, 250))
    im.save(dst)
    return dst


def title_size(title, factor):
    n = max(len(part) for part in title.split('\n'))
    base = 42 if n <= 20 else 38 if n <= 24 else 34 if n <= 28 else 30
    return round(base * factor)


def breaks(lang):
    # Japanese: break at phrase boundaries, not mid-word. Korean has spaces.
    if lang.startswith('ja'):
        return 'word-break:auto-phrase;'
    if lang.startswith('ko'):
        return 'word-break:keep-all;'
    return ''


def shot_html(lang, i, cap, img, title_font, body_font, factor):
    bg, dot, ray, head, sub, sbg, stop, rot = STYLE[i]
    wb = breaks(lang)
    title, subtitle, sticker = cap
    title = title.replace('\n', '<br>')
    ts = title_size(title, factor)
    return f"""<!doctype html><html><head><meta charset="utf-8">
<link href="{FONTS}" rel="stylesheet">
<style>html,body{{margin:0;width:360px;height:640px;overflow:hidden}}</style></head><body>
<div style="position:relative;width:360px;height:640px;overflow:hidden;background-color:{bg};background-image:radial-gradient({dot} 1.2px, transparent 1.5px);background-size:16px 16px;font-family:{body_font};color:#1f1a33">
<div style="position:absolute;left:50%;top:230px;width:900px;height:900px;margin:-450px 0 0 -450px;border-radius:50%;background:repeating-conic-gradient({ray} 0 9deg, transparent 9deg 18deg);"></div>
<div style="position:relative;padding:44px 24px 0;display:flex;flex-direction:column;align-items:center;gap:12px;text-align:center;">
<div lang="{lang}" style="font-family:{title_font};font-weight:900;font-size:{ts}px;line-height:1.02;color:{head};text-shadow:3px 4px 0 #1f1a33;text-wrap:balance;max-width:320px;{wb}">{title}</div>
<div lang="{lang}" style="font-size:16px;font-weight:700;line-height:1.3;color:{sub};text-wrap:balance;max-width:300px;{wb}">{subtitle}</div>
</div>
<div style="position:absolute;left:50%;top:214px;width:252px;margin-left:-126px;transform:rotate({rot}deg);">
<div style="border:7px solid #1f1a33;border-radius:36px;background:#1f1a33;box-shadow:0 8px 0 rgba(31,26,51,.9);overflow:hidden;"><img src="file:///{img.replace(os.sep, '/')}" style="display:block;width:100%;border-radius:29px;"></div>
<div lang="{lang}" style="position:absolute;top:{stop}px;right:-22px;background:{sbg};border:2.5px solid #1f1a33;border-radius:12px;box-shadow:0 4px 0 #1f1a33;padding:6px 11px;font-size:14px;font-weight:800;letter-spacing:.5px;color:#1f1a33;transform:rotate(8deg);white-space:nowrap;font-family:{body_font}">{sticker}</div>
</div></div></body></html>"""


def fg_html(lang, data, title_font, body_font):
    a = os.path.join(SRC, '02_gameplay_held.png').replace(os.sep, '/')
    b = os.path.join(SRC, '04_win_result.png').replace(os.sep, '/')
    return f"""<!doctype html><html><head><meta charset="utf-8">
<link href="{FONTS}" rel="stylesheet">
<style>html,body{{margin:0;width:512px;height:250px;overflow:hidden}}</style></head><body>
<div style="position:relative;width:512px;height:250px;overflow:hidden;background-color:#ff5a36;background-image:radial-gradient(rgba(31,26,51,.14) 1.2px, transparent 1.5px);background-size:14px 14px;font-family:{body_font};">
<div style="position:absolute;left:370px;top:125px;width:900px;height:900px;margin:-450px 0 0 -450px;border-radius:50%;background:repeating-conic-gradient(rgba(255,194,51,.3) 0 9deg, transparent 9deg 18deg);"></div>
<div style="position:absolute;left:34px;top:0;bottom:0;display:flex;flex-direction:column;justify-content:center;gap:12px;">
<div style="display:flex;align-items:center;font-family:'Bagel Fat One',sans-serif;font-size:50px;line-height:1;color:#fff;text-shadow:3px 5px 0 #1f1a33;">P<div style="width:36px;height:36px;margin:11px 2px 0;border-radius:50%;background:#ffc233;border:3px solid #1f1a33;box-sizing:border-box;box-shadow:inset 0 -4px 0 rgba(0,0,0,.16), inset 0 3px 0 rgba(255,255,255,.45), 0 4px 0 #1f1a33;display:flex;align-items:center;justify-content:center;"><div style="width:30%;height:30%;border-radius:50%;background:#1f1a33;"></div></div>urfect</div>
<div lang="{lang}" style="align-self:flex-start;font-size:13px;font-weight:800;letter-spacing:2px;background:#1f1a33;color:#fff3df;border-radius:8px;padding:4px 12px;transform:rotate(-2deg);">{data['tag']}</div>
<div lang="{lang}" style="font-size:15px;font-weight:700;color:#fff;line-height:1.35;max-width:230px;text-wrap:balance;{breaks(lang)}">{data['fg']}</div>
</div>
<div style="position:absolute;left:318px;top:38px;width:104px;transform:rotate(-8deg);border:4px solid #1f1a33;border-radius:20px;background:#1f1a33;box-shadow:0 5px 0 #1f1a33;overflow:hidden;"><img src="file:///{a}" style="display:block;width:100%;border-radius:16px;"></div>
<div style="position:absolute;left:398px;top:22px;width:104px;transform:rotate(7deg);border:4px solid #1f1a33;border-radius:20px;background:#1f1a33;box-shadow:0 5px 0 #1f1a33;overflow:hidden;"><img src="file:///{b}" style="display:block;width:100%;border-radius:16px;"></div>
</div></body></html>"""


def render(html, png, w, h, scale):
    path = png[:-4] + '.html'
    open(path, 'w', encoding='utf-8').write(html)
    subprocess.run([CHROME, '--headless=new', '--disable-gpu', '--hide-scrollbars',
                    '--allow-file-access-from-files', f'--window-size={w},{h}',
                    f'--force-device-scale-factor={scale}', '--virtual-time-budget=8000',
                    f'--screenshot={png}', 'file:///' + path.replace(os.sep, '/')],
                   check=True, capture_output=True)
    os.remove(path)
    im = Image.open(png).convert('RGB')  # Play wants no alpha
    im.save(png)
    return im.size


def main():
    caps = json.load(open(os.path.join(HERE, 'captions.json'), encoding='utf-8'))
    langs = sys.argv[1:] or list(caps)
    settings = masked_settings()
    for lang in langs:
        data = caps[lang]
        tf, bf, factor = stacks(lang)
        d = os.path.join(OUT, lang)
        os.makedirs(d, exist_ok=True)
        for i, cap in enumerate(data['shots']):
            img = settings if IMGS[i] == '11_settings' else os.path.join(SRC, IMGS[i] + '.png')
            png = os.path.join(d, f'0{i + 1}_play_{NAMES[i]}.png')
            size = render(shot_html(lang, i, cap, img, tf, bf, factor), png, 360, 640, 3)
        fg = os.path.join(d, 'feature_graphic_1024x500.png')
        render(fg_html(lang, data, tf, bf), fg, 512, 250, 2)
        print(lang, size, 'ok')


main()
