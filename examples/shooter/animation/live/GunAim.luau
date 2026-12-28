-- SALTLINE gun aim (client): bullets fly straight out of the barrel, so the barrel has to point at what the crosshair is on. The aim clips
-- come close; this turns the chest, arms and gun together by the few degrees that are missing.
-- Your own gun: SaltlineClient says where to aim and when a shot is due, MovementAnimations calls step() once the engine has posed the body.
-- Everybody else's, whose turn is not sent to your screen: SaltlineClient reports their shots to fired(), and others() turns them to match.
local GunAim = {
	spot = nil :: Vector3?, -- what the crosshair is on
	look = Vector3.zAxis, -- which way the camera looks
	want = false, -- a shot is due or waiting: the gun has to come up
	sharp = 0, -- 0 to 1: how close the next shot is. At 1 the barrel is exactly on the spot, before that the kick of the last one shows
	raised = false, -- the hands hold the gun up to aim (MovementAnimations)
	loose = false, -- the hands can't aim at all now, as in the water: shots go to the spot, whatever the barrel does
	off = math.huge, -- degrees between the barrel and the spot, as the body is posed now
}
local MOST = 35 -- degrees the body turns at most: walking with a rifle and looking straight down takes 28. Beyond that the shot goes where the barrel points
local LEVEL, LATE = 2, 0.3 -- a shot waits until the barrel is this many degrees from the spot, but not longer than this many seconds
local SETTLE = 0.25 -- seconds after a shot in which its kick is left alone
local RISE = NumberRange.new(0.05, 0.13) -- seconds after the hands start to lift the gun: from when this counts, and when fully

local JOINTS = { { "LowerTorso", "Root" }, { "UpperTorso", "Waist" }, { "RightUpperArm", "RightShoulder" }, { "RightLowerArm", "RightElbow" }, { "RightHand", "RightWrist" } }
type Body = { Joints: { any }, At: { { CFrame } }, Turn: CFrame, Base: CFrame, Set: CFrame?, Up: number }
local bodies: { [Instance]: Body } = setmetatable({}, { __mode = "k" }) :: any
local function bodyOf(character: Instance): Body?
	local known = bodies[character]
	if known then return known end
	local joints, at = {}, {}
	for i, names in JOINTS do
		local limb = character:FindFirstChild(names[1])
		local joint: any = limb and limb:FindFirstChild(names[2])
		if joint and joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
			at[i] = { joint.Attachment0.CFrame, joint.Attachment1.CFrame:Inverse() }
		elseif joint and joint:IsA("Motor6D") then
			at[i] = { joint.C0, joint.C1:Inverse() }
		else
			return nil
		end
		joints[i] = joint
	end
	local new: Body = { Joints = joints, At = at, Turn = CFrame.identity, Base = CFrame.identity, Up = 0 }
	bodies[character] = new
	return new
end

-- The way from there to the spot. If that is nearer than the barrel's end, the way the camera looks
local function toward(from: Vector3, spot: Vector3, look: Vector3): Vector3
	local way = spot - from
	return if way:Dot(look) < 1 then look else way.Unit
end
-- The shortest turn from one direction to another, no further than MOST
local function between(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-5 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.min(math.atan2(axis.Magnitude, a:Dot(b)), math.rad(MOST)))
end

-- The waist in the world, and the end of the barrel as the waist sees it, before any turning. Nil without a gun in the hand
local function aimed(character: Instance, root: BasePart, body: Body, base: CFrame): (CFrame?, CFrame?)
	local tool, j, at = character:FindFirstChildOfClass("Tool"), body.Joints, body.At
	local hand = character:FindFirstChild("RightHand")
	local muzzle: any, grip: any = tool and tool:FindFirstChild("Muzzle", true), hand and hand:FindFirstChild("RightGrip")
	if not muzzle or not grip then return nil, nil end
	local barrel = base * at[2][2]
	for i = 3, 5 do barrel = barrel * at[i][1] * j[i].Transform * at[i][2] end
	return root.CFrame * at[1][1] * j[1].Transform * at[1][2] * at[2][1], barrel * grip.C0 * grip.C1:Inverse() * muzzle.CFrame
end
-- What the engine made of the waist. If it skipped a frame, what is there now is still ours
local function baseOf(body: Body): CFrame
	local now = body.Joints[2].Transform
	return if now == body.Set then body.Base else now
end
local function apply(body: Body, base: CFrame, turn: CFrame)
	local waist = body.Joints[2]
	waist.Transform = turn * base
	body.Base, body.Set = base, waist.Transform
end
-- Back to how the clips have it. True once it is there
local function relax(body: Body, dt: number): boolean
	body.Turn = body.Turn:Lerp(CFrame.identity, 1 - math.exp(-14 * dt))
	if select(2, body.Turn:ToAxisAngle()) >= 0.002 then return false end
	body.Turn, body.Set = CFrame.identity, nil
	return true
end

-- Right after the engine and GunParts have posed the body (RunService.PreSimulation)
function GunAim.step(character: Instance, root: BasePart, dt: number)
	local body = bodyOf(character)
	if not body then return end
	local base, spot = baseOf(body), GunAim.spot
	local pivot, barrel = nil, nil
	if GunAim.raised and spot then pivot, barrel = aimed(character, root, body, base) end
	body.Up = if barrel then body.Up + dt else 0
	GunAim.off = math.huge
	if pivot and barrel then
		local to, from, way = pivot:PointToObjectSpace(spot :: Vector3), barrel.Position, barrel.LookVector -- all as the waist sees it
		-- The point on the barrel's line that is as far from the waist as the spot is: turned onto the spot, the whole line goes through it
		local along = from:Dot(way)
		local inside = along * along - from:Dot(from) + to:Dot(to)
		local reach = if inside > 0 then math.sqrt(inside) - along else 0
		local look = pivot:VectorToObjectSpace(GunAim.look)
		local goal = if reach < 1 then between(way, look) else between((from + way * reach).Unit, to.Unit)
		goal = CFrame.identity:Lerp(goal, math.clamp((body.Up - RISE.Min) / (RISE.Max - RISE.Min), 0, 1))
		if GunAim.sharp >= 1 then
			body.Turn = goal
		elseif os.clock() - ((character:FindFirstChildOfClass("Tool") :: Tool):GetAttribute("Shot") or 0) > SETTLE then
			body.Turn = body.Turn:Lerp(goal, 1 - math.exp(-30 * dt))
		end
		local now = body.Turn:Lerp(goal, GunAim.sharp)
		GunAim.off = math.deg((now * way):Angle(toward(now * from, to, look)))
		apply(body, base, now)
	elseif not relax(body, dt) then
		apply(body, base, body.Turn)
	end
end

---------------------------------------------------------------- everybody else
local HOLD = 0.6 -- seconds their gun stays up after a shot (AIM_HOLD in MovementAnimations)
local RANGE = math.rad(50) -- how far up and down the aim clips reach (AIM_RANGE there)
type Line = { Way: Vector3, At: number, Auto: boolean, Lift: number?, Body: Body? }
local lines: { [Instance]: Line } = {} -- not a weak table: it would forget people halfway, as nothing else here holds on to them. others() clears it
-- One of their shots, and the way it flies
function GunAim.fired(character: Instance, way: Vector3, auto: boolean?)
	local root: any = character:FindFirstChild("HumanoidRootPart")
	local line = lines[character]
	if root then lines[character] = { Way = root.CFrame:VectorToObjectSpace(way), At = os.clock(), Auto = auto == true, Body = line and line.Body } end
end
local function pitchOf(way: Vector3): number return math.asin(math.clamp(way.Y, -1, 1)) end
-- The turn that brings their barrel onto the line of their last shot. Nil if the gun is not up. Sideways it follows all the time, since the hips
-- swing at every step. Up and down it is set once a shot, or it would undo the kick, which only goes up. A single shot kicks hard and may have
-- begun to here already: of such a gun only how much further up or down they look than the clips reach
local function goalOf(line: Line, root: BasePart, pivot: CFrame, barrel: Vector3): CFrame?
	local way, now = line.Way, root.CFrame:VectorToObjectSpace(pivot:VectorToWorldSpace(barrel))
	local pitch = pitchOf(way)
	local lift = line.Lift or if line.Auto then pitch - pitchOf(now) else pitch - math.clamp(pitch, -RANGE, RANGE)
	line.Lift = lift
	local want = (CFrame.Angles(0, math.atan2(-way.X, -way.Z), 0) * CFrame.Angles(math.clamp(pitchOf(now) + lift, -1.5, 1.5), 0, 0)).LookVector
	if now:Angle(want) > math.rad(MOST) then return nil end
	return between(barrel, pivot:VectorToObjectSpace(root.CFrame:VectorToWorldSpace(want)))
end
function GunAim.others(dt: number) -- when step() is called too
	for character, line in lines do
		local body, root: any = character.Parent and (line.Body or bodyOf(character)), character:FindFirstChild("HumanoidRootPart")
		if not body or not root then
			lines[character] = nil
			continue
		end
		line.Body = body
		local base, tool = baseOf(body), character:FindFirstChildOfClass("Tool")
		local recent, goal = os.clock() - line.At < HOLD, nil
		if recent and tool and not tool:GetAttribute("Reloading") then
			local pivot, barrel = aimed(character, root, body, base)
			if pivot and barrel then goal = goalOf(line, root, pivot, barrel.LookVector) end
		end
		if goal then
			body.Turn = body.Turn:Lerp(goal, 1 - math.exp(-30 * dt))
		elseif relax(body, dt) then
			if not recent then lines[character] = nil end
			continue
		end
		apply(body, base, body.Turn)
	end
end

function GunAim.level(): boolean return GunAim.loose or GunAim.off < LEVEL end -- the barrel is up and on the spot
-- Whether a shot may go off. One that has waited too long does so anyway, along the barrel
local waiting: number? = nil
function GunAim.ready(now: number): boolean
	if GunAim.level() then
		waiting = nil
		return true
	end
	waiting = waiting or now
	return now - (waiting :: number) > LATE
end
function GunAim.rest() waiting = nil end -- nobody wants to shoot
return GunAim
