# python grant.py IDS.json [NameA,NameB]     env: STUDIO (any open place; the place itself is not touched), UNIVERSE_ID
# IDS.json is {"ClipName": "rbxassetid://123", ...}. Gives the game (all its places) "Use" of these animations, 50 at a time (Roblox takes no more per
# request), and counts Roblox's answer for each one. Giving it twice changes nothing. A permission given to a game can NOT be taken back: ask the user first.
import json, os, re, sys, time
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
UNIVERSE = os.environ["UNIVERSE_ID"]
ids = {k: int(re.search(r"\d+", str(v)).group()) for k, v in json.load(open(sys.argv[1])).items() if v}
if len(sys.argv) > 2: ids = {k: ids[k] for k in sys.argv[2].split(",")}
want = sorted(set(ids.values())); name = {v: k for k, v in ids.items()}
print(len(want), "animations")
s = Studio(os.environ["STUDIO"]); good, bad = set(), []
for i in range(0, len(want), 50):
    part = want[i:i + 50]
    body = json.dumps({"subjectType": "Universe", "subjectId": UNIVERSE, "action": "Use", "requests": [{"assetId": a, "grantToDependencies": False} for a in part]})
    t = str(s.call("open_cloud_invoke", 60, method="PATCH", endpoint="/asset-permissions-api/v1/assets/permissions", scopes=["asset-permissions:write"], body=body)).replace("\\", "")
    m = re.search(r'successAssetIds"\s*:\s*\[([^\]]*)\]', t)
    new = {int(x) for x in re.findall(r"\d+", m.group(1))} if m else set()
    good |= new
    if new != set(part): bad.append(t[:500]); print("batch", i // 50 + 1, "answered for", len(new), "of", len(part), t[:400])
    if not m: break
    time.sleep(0.4)
s.close()
print("Roblox says yes for", len(good), "of", len(want), "| missing:", [name[a] for a in want if a not in good][:30])
