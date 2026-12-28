"""The film place's Studio, and only that one: Cinematic Studio (the film place, saved to Roblox by the user on 2026-12-27) or a new place that is not on Roblox. Never the first or only one.
In Cinematic Studio nothing is changed in Edit: all staging happens inside Play and is gone when Play stops."""
import sys,os,json
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../scripts"))
from studio import Studio as _S
CINEMATIC=1000005
class Studio(_S):
    def find(self):
        t=self.req("tools/call",{"name":"list_roblox_studios","arguments":{}})["content"][0]["text"]; l=json.loads(t)["studios"]
        f=[x for x in l if x.get("placeId")==CINEMATIC or x.get("persistedToCloud") is False and str(x.get("name","")).startswith("Place")]
        if len(f)!=1: raise SystemExit("film place not found:\n"+t)
        self.place=f[0]; return f[0]["id"]
