# list.py : the open places with id, name and Edit/Play
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(); r=s.call("list_roblox_studios", timeout=30); print(r if isinstance(r,str) else [c.get("text") for c in r]); s.close()
