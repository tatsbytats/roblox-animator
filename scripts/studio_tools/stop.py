# stop.py : errors of the client's log, then ends a Play that YOU started. Never the user's
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"])
print(s.lua('local n, o = 0, {} for _, m in game:GetService("LogService"):GetLogHistory() do if m.messageType == Enum.MessageType.MessageError then n += 1 if n < 8 then table.insert(o, m.message:sub(1, 200)) end end end return n .. " errors " .. table.concat(o, " | ")',"Client",15))
print(str(s.call("start_stop_play", timeout=60, is_start=False))[:120]); print(s.mode()); s.close()
