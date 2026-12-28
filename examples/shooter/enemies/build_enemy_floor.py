# Puts one enemy's figures on Workspace.AnimationFloor (test floor only; the game itself is not touched). Running it again builds them anew.
# python build_enemy_floor.py KIND MOVES FIGURES [studs its label is in front of it] [size of a disc of sand under it]
# Besides it, a wreck of each enemy in WRECKS: only its Death, so what bullets and grenades do to it can be tried
import sys; K,MV,FG=sys.argv[1:4]; AHEAD=sys.argv[4] if len(sys.argv)>4 else '12'; SAND=sys.argv[5] if len(sys.argv)>5 else '0'; import os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts")); from studio import Studio
s=Studio(os.environ.get("STUDIO")); s.need_edit()
R=lambda p:'[====['+open("../enemies/"+p,encoding="utf-8").read()+']====]'
print(s.lua('''assert(game.PlaceId==1000001) local area=workspace.AnimationFloor
local boss=area.Boss local src=boss.Source local KIND="'''+K+'''"
if src:find('if area:GetAttribute("Show") == "Roller" then',1,true) then
 local a='if area:GetAttribute("Show") == "Roller" then' local i,j=src:find(a,1,true)
 src=src:sub(1,i-1)..'if area:FindFirstChild(tostring(area:GetAttribute("Show"))) then'..src:sub(j+1) assert(loadstring(src)) boss.Source=src
end
assert(src:find('area:FindFirstChild(tostring(area:GetAttribute("Show")))',1,true),"boss line")
for _,n in {"Leaper","Scyther","Nipper","Lantern","Tender","Brute","Urchin","Roller","Lugworm","Drifter","RollerWreck","LugwormWreck","DrifterWreck",KIND} do local old=area:FindFirstChild(n) if old then assert(old:GetAttribute("MovementStudy")) old:Destroy() end end
local function build(KIND,WITH,MOVES,FIGURES,AHEAD,sand)
local home=Instance.new("Model") home.Name=WITH and KIND.."Wreck" or KIND home:SetAttribute("With",WITH) home:SetAttribute("MovementStudy",true) home.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
local function mod(n,t,c) assert(loadstring(t)) local m=Instance.new(c) m.Name=n if c=="Script" then m.RunContext=Enum.RunContext.Client end m.Source=t m.Parent=home return m end
mod("MobTools",'''+R("MobTools.luau")+''',"ModuleScript") mod("BugTools",'''+R("BugTools.luau")+''',"ModuleScript") mod("BloodFX",'''+R("BloodFX.luau")+''',"ModuleScript") mod("AcidFX",'''+R("AcidFX.luau")+''',"ModuleScript") mod("Moves",MOVES,"ModuleScript") local fm=mod("Figures",FIGURES,"ModuleScript") mod("Ragdolls",'''+R("Ragdolls.luau")+''',"ModuleScript") mod("Show",'''+R("EnemyShow.client.luau")+''',"Script")
local c=fm:Clone() local F=require(c) c:Destroy()
local top=area.Floor.Position+Vector3.new(0,area.Floor.Size.Y/2,0)
local function sign(name,at)
 local p=Instance.new("Part") p.Name,p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow="Label_"..name,true,false,false,false,false
 p.Material,p.Color,p.Size=Enum.Material.SmoothPlastic,Color3.fromRGB(38,40,44),Vector3.new(3,.1,11) p.CFrame=CFrame.new(at)*CFrame.Angles(0,-math.pi/2,0)
 local g,l=Instance.new("SurfaceGui"),Instance.new("TextLabel") g.Face,g.SizingMode,g.PixelsPerStud,g.LightInfluence,g.Parent=Enum.NormalId.Top,Enum.SurfaceGuiSizingMode.PixelsPerStud,40,0,p
 l.Size,l.BackgroundTransparency,l.Text,l.TextColor3=UDim2.fromScale(1,1),1,string.upper(name),Color3.fromRGB(236,234,228) l.FontFace,l.TextSize,l.Parent=Font.fromEnum(Enum.Font.GothamBold),88,g p.Parent=home end
for _,def in F.LIST do
 local m=game.ServerStorage.Mobs[KIND]:Clone() m.Name=KIND.."_"..def.Name
 for _,d in m:GetDescendants() do if d:IsA("BasePart") then d.CanCollide,d.CanTouch,d.CanQuery=false,false,d.Transparency<1 elseif d:IsA("Humanoid") or d:IsA("LuaSourceContainer") then d:Destroy() end end
 m.PrimaryPart.Anchored=true m:PivotTo(CFrame.new(top+def.at+F.UP)*CFrame.Angles(0,math.rad(def.way or 180),0)) m.Parent=home
 sign(WITH and KIND.." wreck" or def.Name,top+def.at+Vector3.new(0,.02,AHEAD))
 if sand>0 then local g=Instance.new('Part') g.Name,g.Anchored,g.CanCollide,g.CanTouch,g.CanQuery='Sand',true,false,false,false g.Shape=Enum.PartType.Cylinder g.Material,g.Color,g.Size=Enum.Material.Sand,Color3.fromRGB(214,190,146),Vector3.new(.12,sand,sand) g.CFrame=CFrame.new(top+def.at+Vector3.new(0,.05,0))*CFrame.Angles(0,0,math.pi/2) g.Parent=home end
 for _,b in def.bumps or {} do local w=Instance.new("Part") w.Name,w.Anchored,w.CanTouch,w.Size="Bump",true,false,Vector3.new(b[3],b[4],b[5]) w.Material,w.Color=Enum.Material.SmoothPlastic,Color3.fromRGB(98,102,110) w.CFrame=CFrame.new(top+def.at+Vector3.new(b[1],b[4]/2,b[2]))*CFrame.Angles(0,math.rad(b[6]),0) w.Parent=home end
 if def.wall then local w=Instance.new("Part") w.Name,w.Anchored,w.CanTouch,w.Size="Wall",true,false,Vector3.new(3,9,14) w.Material,w.Color=Enum.Material.SmoothPlastic,Color3.fromRGB(98,102,110) w.Position=top+def.at+Vector3.new(def.wall-1,4.5,0) w.Parent=home end
end
return home end
local made={build(KIND,nil,'''+R(MV)+''','''+R(FG)+''','''+AHEAD+''','''+SAND+''')}
local function wreck(k,mv,fg,at,ahead,sand) if k~=KIND then made[#made+1]=build(k,KIND,mv,(fg:gsub("return F%s*$",function() return 'F.LIST = { { Name = "Death", at = Vector3.new('..at..') } } return F' end)),ahead,sand) end end
for _,h in made do h.Parent=area end area:SetAttribute("Show",KIND)
return "built "..#made.." groups; Show="..area:GetAttribute("Show")''',"Edit",45)); s.close()
