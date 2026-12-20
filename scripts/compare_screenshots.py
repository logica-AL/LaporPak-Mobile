"""Compare actual screenshots with equal physical sizes; no rescaling or fabricated baseline.
Usage: python3 scripts/compare_screenshots.py web.png flutter.png
Requires Pillow. Compare the app content only, without OS bars, with the same state
and pixel ratio. Animated/network map content may differ and should be tested separately.
"""
import sys
from PIL import Image, ImageChops
if len(sys.argv)!=3:
    raise SystemExit("Usage: python3 scripts/compare_screenshots.py web.png flutter.png")
web=Image.open(sys.argv[1]).convert("RGB")
mobile=Image.open(sys.argv[2]).convert("RGB")
if web.size!=mobile.size:
    raise SystemExit(f"Different screenshot dimensions: {web.size} versus {mobile.size}")
diff=ImageChops.difference(web,mobile)
changed=sum(1 for px in diff.getdata() if px!=(0,0,0))
total=web.width*web.height
print(f"Dimensions: {web.width} × {web.height}")
print(f"Exact matching pixels: {total-changed}/{total} ({100*(total-changed)/total:.4f}%)")
print("PASS: exact pixel match" if changed==0 else "DIFFERENT: inspect the actual screenshots")
