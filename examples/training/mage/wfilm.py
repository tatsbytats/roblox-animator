# wfilm.py <png> <cols> t/s/y/dist[/angle[/rise[/x]]] ...    look at stage point (s, y, x) from dist studs away, with effects
import sys, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
import studio
from PIL import Image, ImageDraw
import os
SC = os.environ.get("SC", "MageScene"); ORG = (105 if "Arc" in SC else -10, 0, -200)
NEW = '''local c = game.ReplicatedStorage["@@VFX"]:Clone() c.Name = "__FXPreview" c.PlayEffects:Destroy() c.TimedEffects.Source = c.TimedEffects.Source:gsub("return math.clamp%(1.5 %-[^\\n]+", "return 1") c.TimedEffects.Source = c.TimedEffects.Source:gsub("then return 0 end", "then end") c.Parent = game.ReplicatedStorage
_G.__fx = require(c.TimedEffects).new(workspace.@@) return "ok"'''
STEP = '''_G.__fx.render(%f) for _ = 1, 3 do task.wait() end return ""'''
END = '''if _G.__fx then _G.__fx.destroy() _G.__fx = nil end local c = game.ReplicatedStorage:FindFirstChild("__FXPreview") if c then c:Destroy() end return "ok"'''
NEW = NEW.replace("@@", SC)
st = studio.Studio(); st.need_edit(); ims = []
def go(c):
    r = st.lua(c)
    if "rror" in r: raise SystemExit(r)
    return r
try:
    go(studio.SETUP % dict(scene=SC)); go(NEW)
    shots = [[float(x) for x in a.split("/")] for a in sys.argv[3:]]
    for n, sh in enumerate(shots[:1] + shots):
        t, s, y, d, ang, rise, x = (sh + [12, 0.12, 0][len(sh) - 4:]) if len(sh) < 7 else sh
        go(studio.POSE % dict(scene=SC, t=t)); go(STEP % t); a = math.radians(ang)
        look = [ORG[0] + s, y, ORG[2] + x]; im = st.picture([look[0] + d * math.sin(a), max(2, y + d * rise), look[2] + d * math.cos(a)], look)
        if n == 0: continue
        w, h = im.size; k = min(w, int(h * 1.5)); im = im.crop(((w - k) // 2, 0, (w - k) // 2 + k, h)).resize((600, 400)); ImageDraw.Draw(im).text((6, 4), "%.2f" % t, fill=(255, 255, 255)); ims.append(im)
finally:
    print(st.lua(END)); print(st.lua(studio.RESTORE % dict(scene=SC))); st.close()
c = int(sys.argv[2]); sheet = Image.new("RGB", (600 * min(c, len(ims)), 400 * (-(-len(ims) // c))))
for i, im in enumerate(ims): sheet.paste(im, (i % c * 600, i // c * 400))
sheet.save(sys.argv[1])
