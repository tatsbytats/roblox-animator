"""film_play.py up | load | down     the FILM PLACE only (Cinematic Studio, or a new place that is not on Roblox). up: 1080p view, Play, stage. load: the stage scripts again. down: stop Play, settings back."""
import sys,os,time
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../scripts"))
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from film_studio import Studio
HERE=os.path.dirname(os.path.abspath(__file__))
VIEW='''local s=game:GetService("StudioDeviceSimulatorService") s:SetDeviceAsync("hd_1080") task.wait(.3) s:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.ActualResolution)
s:SetSimulatorControlAsync("Performance","graphics-play-quality","21") return s:GetDeviceAsync()'''
BACK='''local s=game:GetService("StudioDeviceSimulatorService") pcall(function() s:SetDeviceAsync("hd_1080") task.wait(.3) s:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.FitToWindow) s:SetSimulatorControlAsync("Performance","graphics-play-quality","1") s:StopSimulationAsync() end) return s:GetDeviceAsync()'''
s=Studio(); assert s.lua("return tostring(game.PlaceId)..tostring(workspace:GetAttribute('FilmPlace'))","Edit") in ("0true","1000005true"),"not the film place"
def text(t,**a): return "\n".join(c.get("text","") for c in s.call(t,180,**a))
def load():
    print(s.lua(open(HERE+"/stage_server2.luau",encoding="utf-8").read(),"Server",60)); time.sleep(1)
    print(s.lua(open(HERE+"/stage_client2.luau",encoding="utf-8").read(),"Client",60))
    print(s.lua(open(HERE+"/stage_shots.luau",encoding="utf-8").read(),"Client",60))
a=sys.argv[1]
if a=="up":
    assert "Play" not in s.mode(); print(s.lua(VIEW)); print(text("start_stop_play",is_start=True)[:200]); time.sleep(5); load()
elif a=="load": load()
else:
    if "Play" in s.mode(): print(text("start_stop_play",is_start=False)[:200]); time.sleep(3)
    print(s.mode(),s.lua(BACK))
s.close()
