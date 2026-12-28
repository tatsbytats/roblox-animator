# Builds the Melee Floor from 7_melee_floor.luau, then bakes only the clips named here onto its figures and into MovementClips.
# python build_melee_floor.py "Bat,Katana" "Prone,Crawl" | "all"
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
ALL = "Breakwater Katana Machete Kukri Butterfly Knife Karambit Tomahawk Baton Bat Crowbar Axe Shovel Blunt".split()
sets = ALL if sys.argv[1] == "all" else sys.argv[1].split(","); moves = sys.argv[2].split(",") if len(sys.argv) > 2 else ["Prone", "Crawl"]
names = [s + m for s in sets for m in moves if s + m] + (sys.argv[3].split(",") if len(sys.argv) > 3 else [])
rd = lambda p: open(p, encoding="utf-8").read().replace("\r\n", "\n")
s = Studio(os.environ.get("STUDIO"))
floor = rd("7_melee_floor.luau")
for token, f in (("DEFLECT_FX_SOURCE", "../effects/deflect_effect.luau"), ("BULLETS_SOURCE", "melee_floor_bullets.client.luau"), ("AID_PROPS_SOURCE", "../effects/aid_props.luau")):
    if token in floor: floor = floor.replace("[===[" + token + "]===]", "[===[\n" + rd(f) + "]===]")
print(s.lua(floor, "Edit", 110))
if len(sys.argv) > 1 and sys.argv[1] == "floor": sys.exit()
src = rd("2_clips.luau"); a = "local ONLY = nil "; assert src.count(a) == 1
if moves == ["QuickDraw"]:      # not approved yet: baked beside the game's own draws, under another name
    cut = "---------------------------------------------------------------- bake"; assert src.count(cut) == 1
    src = src.replace(cut, "for _, c in clips do for _, set in { " + ", ".join(f'"{n}"' for n in sets) + " } do if c.name == set .. 'Draw' then c.name = set .. 'QuickDraw' end end end\n" + cut)
print(s.lua(src.replace(a, "local ONLY = { " + ", ".join(f"{n} = true" for n in names) + " } "), "Edit", 110))
WANT = ", ".join(f'"{n}"' for n in names)
print(s.lua('''local bad, n, live = {}, 0, game.ReplicatedStorage.MovementClips
for _, name in { ''' + WANT + ''' } do
	local rig, mine = workspace.MeleeFloor:FindFirstChild("Rig_" .. name), nil
	for _, v in game.ServerStorage.RBX_ANIMSAVES:GetChildren() do if v:IsA("ObjectValue") and v.Value == rig then mine = v:FindFirstChild(name) end end
	local a = live:FindFirstChild(name)
	local gun = rig and rig:FindFirstChild("Gun") and rig.Gun:FindFirstChildOfClass("Model")      -- its saved clip has the gun's loose parts too
	if not (rig and mine and a) or not gun and mine:GetAttribute("Fingerprint") ~= a:GetAttribute("Fingerprint") or rig:GetAttribute("Clip") ~= name then table.insert(bad, name) else n += 1 end
end
return ("figures showing exactly the saved clip: %d, wrong: %s | clips in MovementClips %d"):format(n, #bad == 0 and "none" or table.concat(bad, " "), #live:GetChildren())''', "Edit", 30))
s.close()
