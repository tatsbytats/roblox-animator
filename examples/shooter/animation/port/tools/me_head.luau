local rs, p = game:GetService("RunService"), game.Players.LocalPlayer
local char = p.Character local hum, root = char:WaitForChild("Humanoid"), char:WaitForChild("HumanoidRootPart")
local ctx, give = game.ReplicatedStorage.Inputs.PlayContext, workspace:WaitForChild("TestGive")
local out, errs, keys = { "place " .. game.PlaceId }, {}, 0
local con = game:GetService("LogService").MessageOut:Connect(function(m, t) if t == Enum.MessageType.MessageError then table.insert(errs, m:sub(1, 200)) end end)
local con2 = game:GetService("UserInputService").InputBegan:Connect(function() keys += 1 end)
local names = {} for _, c in game.ReplicatedStorage.MovementClips:GetChildren() do local id = c:GetAttribute("AssetId") if id then names[id] = c.Name end end
local function on(find) local best, w = "-", 0.3 for _, t in hum.Animator:GetPlayingAnimationTracks() do local n = t.Animation and names[t.Animation.AnimationId] if n and n:find(find) and t.WeightCurrent > w then best, w = n, t.WeightCurrent end end return best end
local WANT = { Breakwater = "Breakwater", Karambit = "Karambit", CombatKnife = "Knife", ButterflyKnife = "Butterfly", Kukri = "Kukri", Katana = "Katana", FireAxe = "Axe", Sledgehammer = "Blunt", PoliceBaton = "Baton", Tomahawk = "Tomahawk", Crowbar = "Crowbar", FoldingShovel = "Shovel", BaseballBat = "Bat", Machete = "Machete" }
local way = Vector3.zero
pcall(function() rs:UnbindFromRenderStep("TestMove") end)
rs:BindToRenderStep("TestMove", 150, function() local t = os.clock() hum:Move(if way == true then Vector3.new(math.cos(t * 0.8), 0, math.sin(t * 0.8)) else way, false) end)
local function take(kind) give:InvokeServer(kind) task.wait(0.1) local t = p.Backpack:FindFirstChild(kind) if t then hum:EquipTool(t) end end
local function hand() local t = char:FindFirstChildOfClass("Tool") return t and t.Name or "nothing" end
local function done() rs:UnbindFromRenderStep("TestMove") con:Disconnect() con2:Disconnect() table.insert(out, ("your keys %d, errors: %s"):format(keys, #errs == 0 and "none" or table.concat(errs, " | "))) return table.concat(out, "\n") end
