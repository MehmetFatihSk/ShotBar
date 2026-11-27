#!/usr/bin/env python3
"""iconset klasöründeki PNG'lerden .icns üretir (iconutil'e alternatif)."""
import os, struct, sys

iconset, out = sys.argv[1], sys.argv[2]
types = [("icp4", "icon_16x16"), ("icp5", "icon_32x32"), ("ic07", "icon_128x128"),
         ("ic08", "icon_256x256"), ("ic09", "icon_512x512"), ("ic11", "icon_16x16@2x"),
         ("ic12", "icon_32x32@2x"), ("ic13", "icon_128x128@2x"), ("ic14", "icon_256x256@2x"),
         ("ic10", "icon_512x512@2x")]
body = b""
for code, name in types:
    data = open(os.path.join(iconset, name + ".png"), "rb").read()
    body += code.encode() + struct.pack(">I", len(data) + 8) + data
with open(out, "wb") as f:
    f.write(b"icns" + struct.pack(">I", len(body) + 8) + body)
