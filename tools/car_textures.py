"""Extract the car's detail maps from the source model, erase trademarks and draw the plate. usage: car_textures.py"""
import json, struct, io, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); O = R + '/assets/car/'
b = open(R + '/art/source/car_concept.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); o = 28 + n
def im(i): v = j['bufferViews'][j['images'][i]['bufferView']]; return Image.open(io.BytesIO(b[o + v.get('byteOffset', 0):][:v['byteLength']]))
im(2).convert('RGB').split()[0].save(O + 'ao.png'); im(0).convert('RGB').save(O + 'mech_n.png'); im(4).convert('RGB').save(O + 'weave_n.png'); im(5).convert('RGB').save(O + 'stitch_n.png')
im(7).convert('RGB').save(O + 'flake_n.png'); im(9).convert('RGB').save(O + 'disc_n.png'); im(8).convert('L').save(O + 'disc_a.png'); im(12).convert('RGB').save(O + 'tread_n.png')
t = im(11).convert('RGB'); t = t.resize((512, 512), Image.LANCZOS); d = ImageDraw.Draw(t)
for r in range(170, 262):                          # sidewall: repaint every lettered ring, keep the moulded ribs
    pass
flat = Image.new('RGB', t.size, (128, 128, 255)); m = Image.new('L', t.size, 0); md = ImageDraw.Draw(m)
md.ellipse((14, 14, 498, 498), fill=255); md.ellipse((58, 58, 454, 454), fill=0); t.paste(flat, (0, 0), m); d = ImageDraw.Draw(t)
import math
for ring in (238, 226, 206):
    for k in range(1440):
        a = k * math.pi / 720; x, y = 256 + math.cos(a) * ring, 256 + math.sin(a) * ring; d.ellipse((x - 1.6, y - 1.6, x + 1.6, y + 1.6), fill=(int(128 + 60 * math.cos(a)), int(128 - 60 * math.sin(a)), 225))
for k in range(180):
    a = k * math.pi / 90; d.line([(256 + math.cos(a) * r, 256 + math.sin(a) * r) for r in (229, 236)], fill=(int(128 - 70 * math.sin(a)), int(128 - 70 * math.cos(a)), 215), width=2)
t.filter(ImageFilter.GaussianBlur(0.6)).save(O + 'side_n.png')
p = Image.new('RGB', (520, 112), (222, 221, 214)); d = ImageDraw.Draw(p); d.rectangle((0, 0, 44, 112), fill=(18, 44, 128)); d.rounded_rectangle((2, 2, 517, 109), 10, outline=(30, 30, 30), width=3)
f = ImageFont.truetype('/System/Library/Fonts/Supplemental/DIN Condensed Bold.ttf', 104); s = 'PO 460 NT'; w = d.textlength(s, font=f); d.text((44 + (476 - w) / 2, 11), s, font=f, fill=(16, 16, 18)); p.save(O + 'plate.png')
