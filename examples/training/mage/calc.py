# calc.py check | calc.py bake out.json      pure maths on the choreography, changes nothing in the place, yields often so a running playtest stays smooth
import os, sys, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
import studio
src = open("mage_check.luau", encoding="utf-8").read()
st = studio.Studio()
try:
    if sys.argv[1] == "check":
        src = src.replace("for i=0,math.round(T*FPS) do local t=i/FPS", "for i=0,math.round(T*FPS) do if i%12==0 then task.wait() end local t=i/FPS", 1)
        
        import re
        for line in st.lua(src, "Edit", 110).splitlines():
            if " | " not in line: print(line); continue
            head, *items = line.split(" | "); runs = {}
            for it in items:
                m = re.match(r"(\d+\.\d+)[ :]([A-Za-z./]*)\s*(.*)", it.strip())
                if not m: continue
                t, k = float(m[1]), m[2]; val = float(re.findall(r"-?[\d.]+|inf", m[3] or "0")[0]) if m[3] else 0
                L = runs.setdefault(k, [])
                if L and t - L[-1][1] < .07: L[-1][1] = t; L[-1][2] = max(L[-1][2], val, key=abs)
                else: L.append([t, t, val])
            print(head); print("   " + "; ".join("%s %s" % (k, ", ".join("%.2f-%.2f (%.2g)" % tuple(r) for r in L)) for k, L in sorted(runs.items(), key=lambda x: x[1][0][0])))
    else:
        i = src.index("local out={}\nif CHECK_ONLY then")
        code = src[:i] + '''local out = {}
local function put(v) for _, n in { v.X, v.Y - 3, v.Z + HOME.A } do table.insert(out, string.format("%.3f", n)) end end
local function dir(v) for _, n in { v.X, v.Y, v.Z } do table.insert(out, string.format("%.3f", n)) end end
for i = @A@, math.min(@B@, math.round(T * FPS)) do if i % 20 == 0 then task.wait() end local a, b = solve("A", i / FPS), solve("B", i / FPS)
	put(a.Sword.Position) dir(a.Sword.YVector) put(b.Sword.Position) dir(b.Sword.YVector)
	for _, r in { a, b } do for _, n in { "LowerTorso", "UpperTorso", "Head" } do put(r[n].Position) end end end
return table.concat(out, ",")'''
        v = [float(x) for k in range(0, 2000, 60) for x in st.lua(code.replace("@A@", str(k)).replace("@B@", str(k + 59)), "Edit", 110).split(",") if x.strip()]; N = ["grip","up","bGrip","bUp","aHip","aChest","aHead","bHip","bChest","bHead"]
        rows = [{k: v[f*30 + i*3 : f*30 + i*3 + 3] for i, k in enumerate(N)} for f in range(len(v)//30)]
        def sweep(a, b, g, u, L):
            w = [b[g][i] + L*b[u][i] - a[g][i] - L*a[u][i] for i in range(3)]; d = sum(w[i]*b[u][i] for i in range(3)); w = [w[i] - d*b[u][i] for i in range(3)]; m = sum(x*x for x in w) ** .5
            return [x/m if m > 1e-3 else 0 for x in w]
        for i, r in enumerate(rows): q = rows[max(0, i-1)]; r["sweep"], r["bSweep"] = sweep(q, r, "grip", "up", 4.6), sweep(q, r, "bGrip", "bUp", 3.3)
        json.dump(rows, open(sys.argv[2], "w")); print(len(rows), "frames")
finally: st.close()
