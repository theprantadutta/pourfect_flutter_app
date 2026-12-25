"""Pourfect App Store previews: full-bleed simulator footage with toy captions.

Usage: render_preview.py <scenes.json> <iphone|ipad> <music.wav> <out.mp4>
Apple wants 886x1920 (iPhone) or 1200x1600 (iPad 13"), 15-30 s, 30 fps max,
H.264 with stereo audio, and only footage captured in the app (text on top is
allowed). Clip paths in the json are relative to the json file.
"""
import json, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

scenes_p, dev, music, out = Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4]
FONTS = Path(__file__).resolve()
for p in [*FONTS.parents]:
    if (p / "assets/fonts").exists(): FONTS = p / "assets/fonts"; break
W, H = {"iphone": (886, 1920), "ipad": (1200, 1600)}[dev]
INK, WHITE = (31, 26, 51), (255, 255, 255)
COL = {"tomato": ((255, 90, 54), WHITE), "yellow": ((255, 194, 51), INK), "blue": ((61, 139, 255), WHITE),
       "mint": ((34, 195, 166), INK), "pink": ((255, 95, 143), WHITE), "lilac": ((167, 139, 250), INK)}
FADE = 0.2
cfg = json.loads(scenes_p.read_text())[dev]
tmp = Path(tempfile.mkdtemp())

def caption(i, s):
    img = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(img)
    p = tmp / f"c{i}.png"
    if not s["title"]:  # the game's own headline says it
        img.save(p); return p
    f = ImageFont.truetype(str(FONTS / "BagelFatOne-Regular.ttf"), s.get("size", 68))
    bg, fg = COL[s["color"]]
    tw = d.textlength(s["title"], font=f); w, h = tw + 88, round(s.get("size", 68) * 1.8)
    x, y = (W - w) / 2, s["y"] * H
    d.rounded_rectangle((x, y + 12, x + w, y + h + 12), 34, fill=INK)
    d.rounded_rectangle((x, y, x + w, y + h), 34, fill=INK)
    d.rounded_rectangle((x + 7, y + 7, x + w - 7, y + h - 7), 27, fill=bg)
    d.text((W / 2, y + h / 2 - 1), s["title"], font=f, fill=fg, anchor="mm")
    img.save(p); return p

inp, fc, t = [], [], 0.0
n = len(cfg)
for s in cfg:
    inp += ["-ss", str(s["a"]), "-t", f'{s["b"]-s["a"]:.3f}', "-i", str(scenes_p.parent / s["src"])]
for i, s in enumerate(cfg):
    inp += ["-loop", "1", "-framerate", "30", "-t", f'{s["b"]-s["a"]:.3f}', "-i", str(caption(i, s))]
for i, s in enumerate(cfg):
    du = s["b"] - s["a"]; t += du
    fc.append(f"[{i}:v]fps=30:start_time=0,scale={W}:{H}:force_original_aspect_ratio=increase:flags=lanczos,crop={W}:{H},"
              f"tpad=stop_mode=clone:stop_duration=1,trim=0:{du:.3f},setpts=PTS-STARTPTS[f{i}]")
    fc.append(f"[{n+i}:v]format=rgba,fade=in:st=0.1:d={FADE}:alpha=1,fade=out:st={du-FADE:.3f}:d={FADE}:alpha=1[c{i}]")
    fc.append(f"[f{i}][c{i}]overlay=0:0:eof_action=pass,format=yuv420p,setsar=1[s{i}]")
fc.append("".join(f"[s{i}]" for i in range(n)) + f"concat=n={n}:v=1:a=0[v]")
fc.append(f"[{2*n}:a]atrim=0:{t:.3f},aresample=48000,aformat=channel_layouts=stereo,"
          f"afade=in:st=0:d=0.3,afade=out:st={t-1.5:.3f}:d=1.5[a]")
assert 15 <= t <= 30, t
subprocess.run(["ffmpeg", "-v", "error", "-y", *inp, "-stream_loop", "-1", "-i", music, "-filter_complex", ";".join(fc),
    "-map", "[v]", "-map", "[a]", "-t", f"{t:.3f}", "-c:v", "libx264", "-profile:v", "high", "-level", "4.0",
    "-b:v", "2300k", "-maxrate", "4M", "-bufsize", "8M", "-preset", "medium", "-r", "30", "-pix_fmt", "yuv420p",
    "-c:a", "aac", "-b:a", "192k", "-ac", "2", "-ar", "48000", "-movflags", "+faststart", out], check=True)
print("ok", round(t, 2), Path(out).stat().st_size // 1024, "KB")
