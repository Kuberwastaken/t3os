#!/usr/bin/env python3
"""Draws desktop.png, the picture behind the windows, from t3os.svg and a dot pattern.

  stick/art/render.py        needs rsvg-convert (librsvg2-bin)

The dots are there for agents: in a screenshot, an app that is still black or white
does not look like an empty desktop. On the main screen, the panel script adds the
version and the name of the PC.
"""
import re
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "root/usr/local/share/t3os/desktop.png"
WIDTH, HEIGHT, MARK = 1440, 900, 420

mark = (HERE / "t3os.svg").read_text()
x, y, w, h = map(float, re.search(r'viewBox="([^"]+)"', mark).group(1).split())
path = re.search(r"<path[^>]+/>", mark).group(0)
picture = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}">
<defs><pattern id="dots" width="12" height="12" patternUnits="userSpaceOnUse"><circle cx="6" cy="6" r="1.3" fill="#46424f"/></pattern></defs>
<rect width="100%" height="100%" fill="#26242b"/><rect width="100%" height="100%" fill="url(#dots)"/>
<g transform="translate({(WIDTH - MARK) / 2} 344) scale({MARK / w}) translate({-x} {-y})">{path}</g></svg>"""
subprocess.run(["rsvg-convert", "-o", OUT], input=picture.encode(), check=True)
