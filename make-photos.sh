#!/usr/bin/env bash
# photos-src/ 의 원본을 청첩장에 쓸 크기로 줄여 docs/photos/ 에 만든다.
# 원본을 바꾸거나 더 넣었으면 ./make-photos.sh 로 다시 돌린 뒤 ./build.sh && git push.
set -euo pipefail
cd "$(dirname "$0")"
[ -x .venv/bin/python3 ] || { echo "먼저: python3 -m venv .venv && ./.venv/bin/pip install pillow"; exit 1; }

./.venv/bin/python3 - <<'PY'
import os, glob, re
from PIL import Image, ImageOps

SRC, OUT = "photos-src", "docs/photos"
os.makedirs(os.path.join(OUT, "full"), exist_ok=True)

# 가운데가 아닌 곳을 기준으로 잘라야 하는 사진 (가로 0~1, 세로 0~1)
FOCUS = {"11": (0.555, 0.5)}   # 가로 사진 — 두 사람이 가운데 오도록

# 확장자 대소문자(.jpg/.JPG/.jpeg)는 가리지 않는다.
files = {}
for p in sorted(glob.glob(os.path.join(SRC, "*"))):
    stem, ext = os.path.splitext(os.path.basename(p))
    if ext.lower() in (".jpg", ".jpeg"):
        files[stem.lower()] = p

def load(stem):
    return ImageOps.exif_transpose(Image.open(files[stem])).convert("RGB")

def write(im, out_name):
    dst = os.path.join(OUT, out_name)
    im.save(dst, "JPEG", quality=82, optimize=True, progressive=True)
    print(f"  {out_name:14s} {im.width}x{im.height:5d}  {os.path.getsize(dst)/1024:6.0f} KB")

def crop(im, stem, out_name, ratio, width):
    """ratio = 가로/세로. FOCUS(기본 가운데)를 기준으로 잘라 width 폭으로 저장."""
    write(ImageOps.fit(im, (width, round(width / ratio)), method=Image.LANCZOS,
                       centering=FOCUS.get(stem, (0.5, 0.5))), out_name)

def full(im, stem):
    """눌러서 크게 볼 때 — 자르지 않고 긴 변 2100px 로."""
    im = im.copy()
    im.thumbnail((2100, 2100), Image.LANCZOS)
    write(im, f"full/{stem}.jpg")

print("표지 (3:4)")
if "cover" in files:
    im = load("cover")
    crop(im, "cover", "cover.jpg", 3/4, 1200)
    full(im, "cover")
else:
    print("  건너뜀 (원본 없음): cover.jpg")

print("갤러리 (2:3)")
n = 0
for stem in files:
    if re.fullmatch(r"[0-9][0-9]", stem):
        im = load(stem)
        crop(im, stem, stem + ".jpg", 2/3, 900)
        full(im, stem)
        n += 1

total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".jpg"))
print(f"\n갤러리 {n}장 · 전체 {total/1024/1024:.1f} MB")
PY
