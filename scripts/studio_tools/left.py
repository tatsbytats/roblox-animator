# left.py : are temporary test objects still in the place? Add the names your own tests use (names here are from the shooter example)
import os,sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from studio import Studio
s=Studio(os.environ["STUDIO"])
if 1:
    print(s.lua('''local o = {} for _, k in { "HoldForTest", "PortDraft", "ClipDraft", "ClipPack", "BroodInstall", "AllTest", "BroodTest", "TestGive", "TestShore", "TestBed", "AllLog", "BroodLog2" } do local x = game:FindFirstChild(k, true) if x then table.insert(o, x:GetFullName()) end end
local L = game.ReplicatedStorage.Saltline return ("place %d, clips %d, BroodmawMoves %s, left behind: %s"):format(game.PlaceId, #game.ReplicatedStorage.MovementClips:GetChildren(), tostring(L:FindFirstChild("BroodmawMoves") ~= nil), #o == 0 and "nothing" or table.concat(o, ", "))''',"Edit",25)); s.close()
