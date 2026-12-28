import re
p='2_clips.luau'; s=open('backup/2_clips.before_short_draws.luau',encoding='utf-8').read().replace('\r\n','\n'); L=s.split('\n')
def block(i):      # first line -> last line of the { } that opens there
    d=0; j=i
    while True:
        d+=L[j].count('{')-L[j].count('}')
        if d<=0: return j
        j+=1
def row(weapon):   # the "Draw" row of the kit that starts with `local X = { name = weapon`, the last one of that name
    start=[k for k,l in enumerate(L) if re.search(r'local \w+ = \{ name = "%s", '%weapon,l)][-1]
    return next(k for k in range(start,len(L)) if re.search(r'\{ "Draw", ',L[k]))
def put(i,j,text): L[i:j+1]=text.strip('\n').split('\n')
HIP='{0, V(1.49,-0.08,0.67)}, {0.07, V(1.60,-0.06,0.45)}, {0.12, V(1.75,0.10,0.02)}'
HIPD='{0, V(0.03,0.20,1.40)}, {0.07, V(0.05,-0.10,1.10)}, {0.12, V(0.20,-0.36,0.70)}'
LOW='LAx = { {0,52}, {0.08,64}, {0.20,30}, {0.34,40} }, LAz = { {0,2}, {0.20,-26}, {0.34,-20} }, LE = { {0,84}, {0.08,66}, {0.20,70} }'
NEW={}
NEW['Katana']='''
		{ "Draw", 28/30, 0.62, nil, fn = "draw" },'''
NEW['Baton']='''
			-- Draw: off the belt and whipped open with one flick down beside him, then up into the guard
			{ "Draw", 16/30, 0.32, nil, { dy = { {0,-0.70}, {0.07,-0.82}, {0.15,-0.40}, {0.23,-0.78}, {0.32,-0.74} }, df = { {0,-0.05}, {0.08,-0.08}, {0.23,0.16}, {0.32,0.14}, {0.5,0} }, Bh = { {0,0}, {0.14,0.2}, {0.23,0.8}, {0.34,0.6}, {0.48,0} },
				px = { {0,-10}, {0.07,-13}, {0.15,-2}, {0.23,-12}, {0.32,-11} }, py = { {0,-26}, {0.07,-30}, {0.15,-22}, {0.23,0} }, cx = { {0,-20}, {0.07,-24}, {0.15,2}, {0.23,-23}, {0.32,-21} }, cy = { {0,-26}, {0.07,-31}, {0.15,-24}, {0.23,8}, {0.32,8} }, cz = { {0,0}, {0.15,-5}, {0.23,5} },
				LAx = { {0,56}, {0.08,64}, {0.15,46}, {0.23,-8}, {0.32,-4} }, LAz = { {0,2}, {0.15,-18}, {0.23,-32} }, LE = { {0,80}, {0.15,64}, {0.23,54} } },
				{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.60,0.60,-0.66)}, {0.15, V(1.42,1.62,-1.05)}, {0.19, V(1.50,1.35,-1.30)}, {0.23, V(1.60,0.62,-1.15)}, {0.32, V(1.60,0.62,-1.13)}, {16/30, N.G} },
				{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.52,-0.30,0.30)}, {0.15, V(0.40,0.88,-0.10)}, {0.19, V(0.35,0.55,-0.76)}, {0.23, V(0.34,-0.34,-0.88)}, {0.32, V(0.34,-0.34,-0.88)}, {16/30, N.D} }, nil, { free = true } },'''
NEW['Tomahawk']='''
			-- Draw: off the belt, tossed once round in the fingers in front of him, caught as he sinks into the guard
			{ "Draw", 18/30, 0.40, nil, { dy = { {0,-0.72}, {0.07,-0.86}, {0.20,-0.36}, {0.32,-0.40}, {0.42,-0.70}, {0.50,-0.62} }, df = { {0,-0.05}, {0.08,-0.10}, {0.22,0.10}, {0.42,0.06}, {0.58,0} },
				px = { {0,-10}, {0.07,-14}, {0.20,-2}, {0.32,-3}, {0.42,-9} }, py = { {0,-26}, {0.07,-32}, {0.20,-8}, {0.42,-16} }, cx = { {0,-20}, {0.07,-26}, {0.20,-2}, {0.32,-4}, {0.42,-19} }, cy = { {0,-26}, {0.07,-32}, {0.20,2}, {0.32,0}, {0.42,-12} },
				LAx = { {0,56}, {0.08,64}, {0.20,30}, {0.42,54} }, LAz = { {0,2}, {0.20,-22}, {0.42,0} }, LE = { {0,84}, {0.20,70}, {0.42,86} } },
				{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.60,0.47,-0.66)}, {0.17, V(1.25,1.25,-1.38)}, {0.32, V(1.20,1.38,-1.38)}, {0.42, V(1.02,0.62,-1.20)}, {18/30, M.G} },
				{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.52,-0.30,0.30)}, {0.17, V(0.35,0.88,-0.30)}, {0.32, V(0.35,0.88,-0.30)}, {0.42, V(-0.08,0.88,-0.46)}, {18/30, M.D} }, nil,
				{ free = true, twirl = { at = 0.25, axis = V(0, 0.15, -1), deg = { {0,0}, {0.13,0}, {0.17,40}, {0.33,335}, {0.38,360}, {1,360} } } } },'''
NEW['Crowbar']='''
		-- Draw: ripped off the belt one-handed, up in one short arc and smacked into the left palm
		{ "Draw", 18/30, 0.38, nil, { dy = { {0,-0.68}, {0.07,-0.82}, {0.18,-0.28}, {0.27,-0.70}, {0.38,-0.58} }, df = { {0,-0.05}, {0.08,-0.10}, {0.19,0.10}, {0.27,0.10}, {0.55,0} },
			px = { {0,-10}, {0.07,-14}, {0.18,1}, {0.27,-10}, {0.38,-8} }, py = { {0,-26}, {0.07,-32}, {0.18,-10}, {0.27,-20} }, cx = { {0,-20}, {0.07,-26}, {0.18,5}, {0.27,-18}, {0.38,-14} }, cy = { {0,-26}, {0.07,-32}, {0.18,-6}, {0.27,-18}, {0.38,-16} },
			LAx = { {0,54}, {0.08,64}, {0.18,40} }, LAz = { {0,2}, {0.18,-10} }, LE = { {0,84}, {0.18,70} } },
			{ {0, V(1.72,-0.04,0.45)}, {0.06, V(1.85,0.02,0.09)}, {0.11, V(1.85,0.70,-0.60)}, {0.15, V(1.35,1.35,-1.15)}, {0.20, V(0.90,1.45,-1.20)}, {0.27, V(0.47,0.82,-1.06)}, {0.38, V(0.46,0.96,-1.08)}, {18/30, C.G} },
			{ {0, V(-0.10,0.55,0.95)}, {0.06, V(0.30,0.20,0.90)}, {0.11, V(0.90,0.02,0.10)}, {0.15, V(0.62,0.40,-0.65)}, {0.20, V(0.45,0.85,-0.25)}, {0.27, V(0.34,0.88,0.20)}, {0.38, C.D}, {18/30, C.D} }, nil,
			{ free = true, hold = 0.50, grab = { {0,0}, {0.17,0}, {0.27,1}, {1,1} } } },'''
NEW['Shovel']='''
		-- Draw: off the belt, both hands on it and one short thrust straight ahead, then back to the shoulder
		{ "Draw", 20/30, 0.38, nil, { dy = { {0,-0.70}, {0.08,-0.86}, {0.22,-0.74}, {0.36,-0.70} }, df = { {0,-0.06}, {0.10,-0.16}, {0.22,0.32}, {0.36,0.28}, {0.62,0} }, F = { {0,0.56}, {0.10,0.56}, {0.21,1.06}, {0.40,1.04}, {0.58,0.56} }, Fy = { {0,0.25}, {0.10,0.25}, {0.155,0.38}, {0.21,0.25}, {0.40,0.25}, {0.49,0.36}, {0.58,0.25} }, Bh = { {0,0}, {0.12,0.1}, {0.22,1}, {0.38,0.8}, {0.58,0} },
			px = { {0,-10}, {0.08,-14}, {0.22,-12}, {0.36,-11} }, py = { {0,-26}, {0.10,-36}, {0.22,14}, {0.36,12} }, cx = { {0,-20}, {0.08,-25}, {0.22,-11}, {0.36,-9} }, cy = { {0,-26}, {0.10,-34}, {0.22,24}, {0.36,21} }, cz = { {0,0}, {0.10,-5}, {0.22,4} },
			LAx = { {0,52}, {0.08,60}, {0.16,40} }, LAz = { {0,2}, {0.16,0} }, LE = { {0,84}, {0.16,70} } },
			{ {0, V(1.72,-0.04,0.45)}, {0.06, V(1.80,-0.02,0.11)}, {0.12, V(1.60,0.42,-0.60)}, {0.18, V(1.05,0.72,-0.95)}, {0.25, V(0.55,1.10,-1.60)}, {0.38, V(0.55,1.07,-1.57)}, {20/30, F.G} },
			{ {0, V(-0.10,0.55,0.95)}, {0.06, V(0.30,0.20,0.90)}, {0.12, V(0.92,0.05,0.05)}, {0.18, V(0.45,0.28,-0.85)}, {0.25, V(0,0.22,-0.97)}, {0.38, V(0,0.24,-0.97)}, {20/30, F.D} }, nil,
			{ free = true, hold = 0.72, grab = { {0,0}, {0.10,0}, {0.24,1}, {1,1} } } },'''
NEW['Bat']='''
		-- Draw: dragged up from behind him, one lazy arc through the front and dropped on the shoulder, where it bounces once
		{ "Draw", 20/30, 0.52, nil, { dy = { {0,-0.62}, {0.08,-0.78}, {0.24,-0.10}, {0.36,-0.36}, {0.46,-0.20} }, df = { {0,-0.06}, {0.09,-0.10}, {0.24,0.10}, {0.40,0} },
			px = { {0,-10}, {0.08,-14}, {0.24,3}, {0.36,-5}, {0.48,0} }, py = { {0,-26}, {0.08,-34}, {0.22,-8}, {0.36,-18} }, cx = { {0,-18}, {0.08,-25}, {0.24,8}, {0.36,-6}, {0.46,3} }, cy = { {0,-26}, {0.08,-34}, {0.22,2}, {0.36,-10} }, cz = { {0,0}, {0.10,-6}, {0.24,4}, {0.36,-4} },
			LAx = { {0,46}, {0.08,58}, {0.24,-6}, {0.40,-10} }, LAz = { {0,-4}, {0.24,-36}, {0.40,-16} }, LE = { {0,60}, {0.24,34}, {0.40,24} } },
			{ {0, V(1.72,0.05,0.30)}, {0.08, V(1.80,0.10,0.15)}, {0.14, V(1.95,0.45,-0.35)}, {0.20, V(1.70,1.00,-1.15)}, {0.27, V(1.42,1.75,-1.10)}, {0.36, T.G - V(0,0.06,0)}, {0.44, T.G + V(0,0.06,0)}, {0.52, T.G}, {20/30, T.G} },
			{ {0, V(0.28,-0.30,0.90)}, {0.08, V(0.42,-0.26,0.86)}, {0.14, V(0.97,-0.10,0.05)}, {0.20, V(0.55,0.25,-0.80)}, {0.27, V(0.20,0.95,-0.20)}, {0.36, T.D}, {0.44, T.D + V(0,0.16,0)}, {0.52, T.D}, {20/30, T.D} }, nil, { free = true } },'''
NEW['Axe']='''
			-- Draw: reached for over the shoulder, torn off the back in one arc and slapped into the left hand
			{ "Draw", 22/30, 0.44, nil, { dy = { {0,-0.62}, {0.08,-0.74}, {0.20,-0.16}, {0.33,-0.86}, {0.44,-0.68} }, df = { {0,-0.05}, {0.09,-0.10}, {0.20,0}, {0.33,0.14}, {0.44,0.10}, {0.7,0} },
				px = { {0,-8}, {0.08,-12}, {0.20,4}, {0.33,-12}, {0.44,-9} }, py = { {0,-26}, {0.08,-30}, {0.20,-16}, {0.33,-16} }, cx = { {0,-12}, {0.08,-18}, {0.20,12}, {0.33,-26}, {0.44,-20} }, cy = { {0,-24}, {0.08,-30}, {0.20,-14}, {0.33,-8}, {0.44,-10} }, cz = { {0,4}, {0.08,8}, {0.20,-5}, {0.33,0} },
				LAx = { {0,60}, {0.08,72}, {0.20,70} }, LAz = { {0,-2}, {0.20,-8} }, LE = { {0,74}, {0.20,56} } },
				{ {0, V(1.30,1.95,0.45)}, {0.07, V(1.34,1.98,0.46)}, {0.13, V(1.45,2.35,0.10)}, {0.18, V(1.30,2.45,-0.35)}, {0.24, V(1.05,1.85,-1.15)}, {0.33, V(0.60,0.36,-1.04)}, {0.44, V(0.57,0.54,-0.98)}, {22/30, A1.G} },
				{ {0, V(-0.80,-0.52,0.30)}, {0.07, V(-0.78,-0.55,0.30)}, {0.13, V(-0.25,-0.45,0.86)}, {0.18, V(0.05,0.35,0.93)}, {0.24, V(-0.05,0.98,0.10)}, {0.33, V(-0.60,0.68,-0.38)}, {0.44, A1.D}, {22/30, A1.D} }, nil,
				{ free = true, hold = -1.25, grab = { {0,0}, {0.13,0}, {0.38,1}, {1,1} } } },'''
NEW['Blunt']='''
			-- Draw: dragged round from behind him with his whole back and let fall in front, the head thudding down into the hold
			{ "Draw", 26/30, 0.52, nil, { dy = { {0,-0.74}, {0.12,-0.90}, {0.28,-0.40}, {0.42,-0.76}, {0.54,-0.60} }, df = { {0,-0.08}, {0.12,-0.16}, {0.30,0.10}, {0.42,0.18}, {0.56,0.10}, {0.8,0} }, F = { {0,0.56}, {0.20,0.56}, {0.36,0.70}, {0.60,0.69}, {0.80,0.56} }, Fy = { {0,0.25}, {0.20,0.25}, {0.28,0.42}, {0.36,0.25}, {0.60,0.25}, {0.70,0.36}, {0.80,0.25} }, Bh = { {0,0}, {0.22,0.2}, {0.38,0.8}, {0.56,0.5}, {0.78,0} },
				px = { {0,-14}, {0.12,-18}, {0.28,-2}, {0.42,-16}, {0.54,-12} }, py = { {0,-30}, {0.12,-42}, {0.28,-14}, {0.42,2} }, cx = { {0,-24}, {0.12,-30}, {0.28,-2}, {0.42,-30}, {0.54,-22} }, cy = { {0,-28}, {0.12,-38}, {0.28,-12}, {0.42,12}, {0.54,6} }, cz = { {0,-4}, {0.12,-7}, {0.28,2}, {0.42,3} },
				LAx = { {0,52}, {0.12,58}, {0.26,40} }, LAz = { {0,2}, {0.26,0} }, LE = { {0,80}, {0.26,60} } },
				{ {0, V(1.33,0.04,0.50)}, {0.12, V(1.60,0.04,0.10)}, {0.20, V(1.60,0.42,-0.55)}, {0.28, V(1.22,0.98,-1.16)}, {0.35, V(0.70,0.80,-1.36)}, {0.42, V(0.48,0.60,-1.22)}, {0.54, V(0.34,0.36,-1.08)}, {26/30, S1.G} },
				{ {0, V(0.60,-0.16,0.78)}, {0.12, V(0.62,-0.10,0.78)}, {0.20, V(0.96,0.10,0.10)}, {0.28, V(0.75,0.45,-0.50)}, {0.35, V(0.54,0.16,-0.83)}, {0.42, V(0.50,-0.20,-0.84)}, {0.54, V(0.49,-0.23,-0.86)}, {26/30, S1.D} }, nil,
				{ free = true, hold = 0.66, grab = { {0,0}, {0.16,0}, {0.32,1}, {1,1} } } },'''
NEW['Machete']='''
			-- Draw: ripped off the belt, one hack across in front of him that ends where the guard begins
			{ "Draw", 18/30, 0.34, nil, { dy = { {0,-0.74}, {0.07,-0.90}, {0.15,-0.46}, {0.24,-0.84}, {0.34,-0.78} }, df = { {0,-0.06}, {0.08,-0.12}, {0.24,0.22}, {0.34,0.18}, {0.56,0} }, F = { {0,0.56}, {0.12,0.56}, {0.22,0.92}, {0.38,0.90}, {0.54,0.56} }, Fy = { {0,0.25}, {0.12,0.25}, {0.17,0.36}, {0.22,0.25}, {0.38,0.25}, {0.46,0.34}, {0.54,0.25} }, Bh = { {0,0}, {0.12,0.1}, {0.24,0.9}, {0.36,0.7}, {0.54,0} },
				px = { {0,-10}, {0.07,-16}, {0.15,-4}, {0.24,-12}, {0.34,-11} }, py = { {0,-28}, {0.07,-34}, {0.15,-24}, {0.25,14}, {0.34,13} }, cx = { {0,-22}, {0.07,-28}, {0.15,-2}, {0.24,-23}, {0.34,-20} }, cy = { {0,-28}, {0.07,-34}, {0.15,-30}, {0.25,28}, {0.34,26} }, cz = { {0,0}, {0.15,-6}, {0.24,7} },
				LAx = { {0,60}, {0.08,70}, {0.16,40}, {0.25,-10}, {0.34,-4} }, LAz = { {0,2}, {0.16,-26}, {0.25,-32} }, LE = { {0,80}, {0.16,64}, {0.25,72} } },
				{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.62,0.60,-0.60)}, {0.15, V(1.66,1.38,-0.90)}, {0.19, V(1.05,1.22,-1.48)}, {0.24, V(0.30,1.00,-1.48)}, {0.34, V(0.28,0.98,-1.45)}, {18/30, H.G} },
				{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.60,-0.20,0.30)}, {0.15, V(0.80,0.42,-0.05)}, {0.19, V(0.35,0.10,-0.92)}, {0.24, V(-0.76,0.02,-0.62)}, {0.34, V(-0.82,0.10,-0.52)}, {18/30, H.D} }, nil, { free = true } },'''
for w,t in NEW.items():
    i=row(w)
    if 'LATE' in L[i]:      # the tomahawk's was wrapped in a function
        while '(function()' not in L[i]: i-=1
        j=next(k for k in range(i,len(L)) if L[k].strip().startswith('end)(),'))
    else: j=block(i)
    while L[i-1].strip().startswith('--'): i-=1      # its old comment goes too
    put(i,j,t)
# the katana's two-part draw is gone
i=next(k for k,l in enumerate(L) if l.startswith('	K.draw = function(w)')); j=next(k for k in range(i,len(L)) if L[k]=='	end'); 
while L[i-1].strip().startswith('--'): i-=1
del L[i:j+1]
i=next(k for k,l in enumerate(L) if l.startswith('	tune(S1, "Draw"')); assert 'S1.D' in L[i+1]; del L[i:i+2]
s='\n'.join(L)
def sub(a,b,n=1):
    global s
    assert s.count(a)==n,(s.count(a),a[:90]); s=s.replace(a,b)
# karambit: the same single turn round the finger, a little quicker
i=s.index('-- Draw: from the back of the belt, one turn'); j=s.index('local function karDraw(t)',i); k=s.index('\nend\n',j)+5
s=s[:i]+'''-- Draw: from the back of the belt, one turn around the finger, caught in the guard
local DRAW_T = 15/30
local drawG, drawA = path { {0, V(1.38,-0.08,0.48)}, {0.05, V(1.45,-0.08,0.42)}, {0.10, V(1.72,0.22,-0.35)}, {0.16, V(1.55,0.72,-0.98)}, {0.27, V(0.80,1.14,-1.32)}, {DRAW_T, KG} }, path { {0, V(0.45,-0.85,-0.2)}, {0.05, V(0.45,-0.85,-0.2)}, {0.18, V(0.45,-0.88,0)}, {DRAW_T, KA} }
local drawSpin, drawIn = curve { {0,0}, {0.07,0}, {0.31,-360}, {DRAW_T,-360} }, channels { cx = { {0,-13}, {0.05,-17}, {0.18,-3}, {0.32,-16}, {DRAW_T,-12} }, cy = { {0,-38}, {0.05,-42}, {0.20,-2}, {DRAW_T,-12} }, hx = { {0,6}, {0.18,-4}, {DRAW_T,13} }, hy = { {0,40}, {0.05,42}, {0.22,12}, {DRAW_T,22} }, dy = { {0,-0.52}, {0.05,-0.62}, {0.18,-0.28}, {0.32,-0.54}, {DRAW_T,-0.40} } }
local function karOut(t)
	local v = {} for n, f in drawIn do v[n] = f(t) end
	return knifePose({ dy = v.dy, pelvis = { -6, -20, 0 }, chest = { v.cx, v.cy, 0 }, head = { v.hx, v.hy, 0 }, LA = { 52, 0, 4 }, LE = 82, LW = 8, L = KL, R = KR }, drawG(t), drawA(t), { spin = drawSpin(t) })
end
local function karDraw(t)
	local p = karOut(t)
	if t > 0.05 and t < 0.20 then      -- solved, the wrist flips over on the way
		local low, high, k = karOut(0.05), karOut(0.20), (t - 0.05) / 0.15
		for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = low[n]:Lerp(high[n], k*k*(3 - 2*k)) end
	end
	local rest = karIdle(0) rest.Handle = p.Handle
	return lerpPose(p, rest, ease((t - 0.34) / (DRAW_T - 0.34)))
end
'''+s[k:]
# katana: the left hand holds the sheath, the blade comes out in one flat arc and the arm stops stretched out to the side (asked 2026-12-26)
sub('''	local both = { hold = 0.62 }
	K.moves = {''','''	local both = { hold = 0.62 }
	-- Draw: one hand on the handle, the other on the sheath at the left hip, exactly where the game hangs it. The blade leaves it in one
	-- flat arc and the sword arm stops stretched out straight to the side, like a T, with the point a little ahead. The left hand stays on
	-- the sheath until he goes into the stance.
	K.draw = function(w)
		local T, BACK = 28/30, 0.62
		local D = { {0, V(-0.08,-0.33,0.94)}, {0.10, V(-0.08,-0.33,0.94)}, {0.145, V(-0.16,-0.30,0.94)}, {0.18, V(-0.70,-0.12,0.70)}, {0.215, V(-1,-0.02,0.0)}, {0.25, V(-0.71,0.05,-0.71)}, {0.29, V(0.09,0.07,-1)}, {0.33, V(0.71,0.05,-0.71)}, {0.37, V(0.93,0.04,-0.36)}, {0.44, V(0.89,0.04,-0.45)}, {BACK, V(0.89,0.05,-0.45)}, {T, w.D} }
		local E = edges(D, { 0.10, 0.37 }, w.E)
		local out = strike(w, T, BACK, { dy = { {0,-0.60}, {0.10,-0.63}, {0.32,-0.34}, {0.42,-0.38}, {BACK,-0.36} }, df = { {0,0}, {0.10,-0.06}, {0.33,0.10}, {BACK,0.08}, {0.9,0} }, px = { {0,0}, {0.10,-3}, {0.33,-1}, {BACK,-1} }, py = { {0,-5}, {0.10,-3}, {0.33,-2} },
			cx = { {0,-32}, {0.10,-37}, {0.22,-14}, {0.34,3}, {BACK,2} }, cy = { {0,39}, {0.10,43}, {0.18,24}, {0.27,-4}, {0.35,-17}, {0.44,-12}, {BACK,-11} }, cz = { {0,15}, {0.10,17}, {0.32,-3}, {BACK,-2} }, LAx = { {0,0} }, LAz = { {0,-20} }, LE = { {0,40} } },
			{ {0, V(-0.29,1.24,-1.10)}, {0.10, V(-0.32,1.20,-1.06)}, {0.145, V(-0.05,1.30,-1.62)}, {0.21, V(0.75,1.36,-1.66)}, {0.26, V(1.80,1.40,-1.40)}, {0.31, V(2.45,1.42,-0.75)}, {0.36, V(2.66,1.44,-0.10)}, {0.44, V(2.66,1.40,-0.16)}, {BACK, V(2.66,1.40,-0.16)}, {T, w.G} }, D, nil, { keep = true, E = E })
		local DV, EV = path(D), path(E)
		return function(t)
			local p = table.clone(out(t))
			local W, chest = world(p), chestOf(p)
			-- the sword arm: straight out from the shoulder, the wrist alone turns the point ahead
			local s = math.clamp((t - 0.25) / 0.11, 0, 1) * (1 - ease((t - BACK) / (T - BACK))) s = s*s*(3 - 2*s)
			if s > 0 then
				local arm = {}
				local up, low, far = solveArm(chest, 1, chest * V(1, 1.363, 0) + chest.Rotation * V(6, -1.75, 0), chest.Rotation * V(0.2, -1, 0.35))
				local d = DV(t).Unit
				local own = EV(t) own = (own - d*own:Dot(d)).Unit
				arm.RightUpperArm, arm.RightLowerArm, arm.RightHand = up, low, far:Inverse() * (frame(d, own) * HAND)
				for n, q in arm do p[n] = p[n]:Lerp(q, s) end
				W = world(p)
			end
			local palm, fore = W.LowerTorso * V(-1.31, 0.02, -0.16), nil      -- the mouth of the sheath
			local to, on = palm, table.clone(p)
			for _ = 1, 6 do
				on.LeftUpperArm, on.LeftLowerArm, fore = solveArm(chest, -1, to, chest.Rotation * V(-0.7, -0.4, 0.9))
				to = palm - fore.UpVector * -0.28
			end
			on.LeftHand = CFrame.identity
			local k = ease((t - 0.60) / (T - 0.60))
			for _, n in { "LeftUpperArm", "LeftLowerArm", "LeftHand" } do p[n] = on[n]:Lerp(p[n], k) end
			return p
		end
	end
	K.moves = {''')
# combat knife: torn out of the sheath, tossed up spinning and caught in the reverse grip (asked 2026-12-26)
i=s.index('	-- Draw: fist on the handle at the right hip, torn up out of the sheath'); j=s.index("	-- The air, slide and dive poses are the karambit's",i)
s=s[:i]+'''	-- Draw: reached across for on the left thigh, where the game wears it, torn out and up across the body and tossed with a flick of the
	-- wrist. The knife spins in the air just right of the head while the empty hand waits under it, then it is snatched out of the air in
	-- the reverse grip and ripped down into the low carry.
	local TD, OFF, ON, HIGH = 28/30, 6/30, 20/30, 1.95                 -- the hand lets go, the hand catches, how high it flies
	local MIDDLE, RING_AT = V(0, -0.45, 0), CFrame.new(0, 0.6, 0)      -- what it turns around in the air; "Handle" poses turn around the ring, like the karambit's
	local dG, dA = path { {0, V(-0.78,0.90,-0.62)}, {0.05, V(-0.76,0.94,-0.66)}, {0.12, V(0.45,0.62,-1.50)}, {OFF, V(1.62,1.18,-1.42)}, {0.25, V(1.66,1.42,-1.34)}, {0.40, V(1.66,0.62,-1.05)}, {0.52, V(1.68,0.86,-1.10)}, {ON, V(1.60,1.55,-1.30)}, {0.73, V(1.34,0.30,-1.10)}, {0.80, V(1.16,-0.16,-0.84)}, {TD, G0} },
		path { {0, V(0.05,-1,0.1)}, {0.05, V(-0.05,-1,0.1)}, {0.10, V(-0.38,-0.92,0.1)}, {0.15, V(-0.78,-0.62,0)}, {OFF, V(-0.97,-0.22,-0.05)}, {0.29, V(-0.90,-0.40,0)}, {0.46, V(-0.25,-0.95,0)}, {0.58, V(0.45,-0.88,0)}, {ON, V(0.55,-0.82,0)}, {0.73, V(0.85,-0.50,-0.05)}, {0.80, V(0.80,-0.60,0)}, {TD, A0} }
	local dB = channels { dy = { {0,-0.52}, {0.05,-0.60}, {OFF,-0.26}, {0.42,-0.46}, {0.60,-0.30}, {0.74,-0.64}, {TD,-0.44} }, px = { {0,-3}, {OFF,-8}, {TD,-8} }, py = { {0,8}, {0.05,9}, {OFF,-14}, {TD,-20} },
		cx = { {0,-32}, {0.05,-34}, {OFF,0}, {0.42,2}, {ON,-1}, {0.75,-21}, {TD,-14} }, cy = { {0,42}, {0.05,44}, {OFF,4}, {0.42,-4}, {ON,6}, {0.76,-15}, {TD,-12} }, cz = { {0,14}, {0.05,15}, {OFF,-4}, {TD,-2} },
		hx = { {0,8}, {0.05,8}, {OFF,12}, {0.42,28}, {0.60,16}, {0.75,20}, {TD,17} }, hy = { {0,-28}, {0.05,-30}, {OFF,-6}, {0.42,-4}, {ON,-4}, {0.78,32}, {TD,30} }, LA = { {0,-6}, {0.05,-8}, {OFF,38}, {TD,46} }, LZ = { {0,-20}, {0.05,-22}, {OFF,-8}, {TD,2} }, LE = { {0,58}, {0.05,56}, {OFF,92}, {0.42,78}, {0.74,94}, {TD,86} } }
	local function reachN(t)
		local v = {} for n, f in dB do v[n] = f(t) end
		return knifePose({ dy = v.dy, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { v.hx, v.hy, 0 }, LA = { v.LA, 0, v.LZ }, LE = v.LE, LW = 8, L = FL, R = FR }, dG(t), dA(t), { pole = POLE })
	end
	local thigh, high = reachN(0.05).RightHand, reachN(OFF).RightHand
	local function tossN(t)      -- the wrist turns over evenly on the way up from the thigh
		local p, k = reachN(t), (t - 0.05) / (OFF - 0.05)
		if k > 0 and k < 1 then p.RightHand = thigh:Lerp(high, k*k*(3 - 2*k)) end
		return p
	end
	-- One throw and one steady spin that begin in the opening hand and end in the closing one
	local from, to = world(tossN(OFF)).RightHand * GRIP, world(tossN(ON)).RightHand * GRIP
	local axis, angle, roll do
		local a, b = from:VectorToWorldSpace(V(0,-1,0)), to:VectorToWorldSpace(V(0,-1,0))
		axis, angle = a:Cross(b).Unit, math.acos(math.clamp(a:Dot(b), -1, 1))
		if axis.Z > 0 then axis, angle = -axis, 2*math.pi - angle end      -- up on the left, over, and down on the right, the way the wrist flicks it
		angle += 2*math.pi
		local left = ((CFrame.fromAxisAngle(axis, angle) * from.Rotation):Inverse() * to.Rotation).XVector
		roll = math.atan2(-left.Z, left.X)
	end
	local function drawN(t)
		local p = tossN(t)
		if t > OFF and t < ON then
			local k = (t - OFF) / (ON - OFF)
			local at = (from * MIDDLE):Lerp(to * MIDDLE, k) + V(0, HIGH*4*k*(1 - k), 0)
			local knife = CFrame.new(at) * CFrame.fromAxisAngle(axis, angle*k) * from.Rotation * CFrame.Angles(0, roll*k, 0) * CFrame.new(-MIDDLE)
			p.Handle = RING_AT:Inverse() * (world(p).RightHand * GRIP):Inverse() * knife * RING_AT
		end
		return lerpPose(p, idleN(0), ease((t - 0.77) / (TD - 0.77)))
	end
'''+s[j:]
sub('	local function add(name, T, fn, prio, more)      -- no "Handle" pose: this knife never turns in the hand\n','	local function add(name, T, fn, prio, more)      -- no "Handle" pose but in the draw: only there the knife leaves the hand\n')
sub('fn = function(t) local p = fn(t) p.Handle = nil return p end }, more or {}))\n	end\n	local function steps(T) return { { 0, "Footstep", "L" }, { T/2, "Footstep", "R" } } end\n	add("Idle", GUN_T, idleN','fn = function(t) local p = fn(t) if name ~= "Draw" then p.Handle = nil end return p end }, more or {}))\n	end\n	local function steps(T) return { { 0, "Footstep", "L" }, { T/2, "Footstep", "R" } } end\n	add("Idle", GUN_T, idleN')
# butterfly: grabbed closed on the left thigh, thrown up, opened in the air, caught by handle A, handle B snaps shut (asked 2026-12-26)
i=s.index('	-- Draw: snatched closed from the right hip'); j=s.index('	-- Trick, after standing still for a while',i)
s=s[:i]+'''	-- Draw: snatched closed from the left thigh, where the game wears it, and thrown up with a flick. In the air it fans open while it
	-- spins, handle A lands in the hand and handle B snaps shut against it.
	local TD, drawB = 27/30, nil do
	local OFF, ON, HIGH = 6/30, 18/30, 1.45                 -- the hand lets go, the hand catches, how high it flies
	local dG, dD = path { {0, V(-0.78,0.90,-0.62)}, {0.05, V(-0.76,0.94,-0.66)}, {0.12, V(0.45,0.62,-1.50)}, {OFF, V(1.52,1.12,-1.36)}, {0.25, V(1.56,1.36,-1.26)}, {0.38, V(1.58,0.66,-1.10)}, {0.49, V(1.58,0.90,-1.14)}, {ON, V(1.50,1.40,-1.24)}, {0.67, V(1.16,0.40,-1.24)}, {0.75, V(0.98,0.34,-1.14)}, {TD, G0} },
		path { {0, V(0.05,-1,-0.1)}, {0.05, V(0,-1,-0.15)}, {0.10, V(-0.50,-0.80,-0.40)}, {0.15, V(-0.55,-0.20,-0.80)}, {OFF, V(-0.10,0.45,-0.90)}, {0.28, V(-0.10,0.70,-0.70)}, {0.45, V(-0.10,0.45,-0.90)}, {ON, V(-0.10,0.72,-0.68)}, {0.67, V(-0.12,0.20,-0.97)}, {0.75, V(-0.12,0.42,-0.90)}, {TD, D0} }
	local dA, dBb = curve { {0,180}, {0.13,180}, {OFF,158}, {0.40,8}, {0.44,0}, {0.48,10}, {0.53,0}, {TD,0} }, curve { {0,180}, {0.17,180}, {0.24,172}, {0.46,58}, {ON,52}, {0.68,0}, {0.71,9}, {0.75,0}, {TD,0} }
	local dC = channels { dy = { {0,-0.52}, {0.05,-0.60}, {OFF,-0.26}, {0.39,-0.44}, {0.54,-0.28}, {0.68,-0.60}, {TD,-0.42} }, px = { {0,-3}, {OFF,-7}, {TD,-7} }, py = { {0,8}, {0.05,9}, {OFF,-14}, {TD,-20} },
		cx = { {0,-32}, {0.05,-34}, {OFF,1}, {0.39,2}, {ON,0}, {0.69,-19}, {TD,-13} }, cy = { {0,42}, {0.05,44}, {OFF,2}, {0.39,-6}, {ON,4}, {0.70,-14}, {TD,-12} }, cz = { {0,14}, {0.05,15}, {OFF,-4}, {TD,-2} },
		hx = { {0,8}, {0.05,8}, {OFF,12}, {0.39,26}, {0.54,14}, {0.69,20}, {TD,16} }, hy = { {0,-28}, {0.05,-30}, {OFF,-4}, {0.39,-2}, {ON,2}, {0.72,30}, {TD,30} }, LA = { {0,-6}, {0.05,-8}, {OFF,38}, {TD,46} }, LZ = { {0,-20}, {0.05,-22}, {OFF,-8}, {TD,2} }, LE = { {0,58}, {0.05,56}, {OFF,92}, {0.39,78}, {0.68,94}, {TD,86} } }
	local function reachB(t)
		local v = {} for n, f in dC do v[n] = f(t) end
		return bladePose({ dy = v.dy, pelvis = { v.px, v.py, 0 }, chest = { v.cx, v.cy, v.cz }, head = { v.hx, v.hy, 0 }, LA = { v.LA, 0, v.LZ }, LE = v.LE, LW = 8, L = FL, R = FR }, dG(t), dD(t))
	end
	local HOLD = CFrame.Angles(rad(50) - pi/2, 0, 0)      -- how the knife lies in the fist
	local function middle(a, b)      -- where the knife balances, as its blade sees it: folded near the blade, open near the hinges
		return V(0,0.87,0)*0.3 + (HINGE + CFrame.Angles(rad(a), 0, 0) * V(0,-0.5,0))*0.35 + (V(0, HINGE.Y, -HINGE.Z) + CFrame.Angles(rad(-b), 0, 0) * V(0,-0.5,0))*0.35
	end
	local low, up = reachB(0.05), reachB(OFF)
	local function tossB(t)      -- the arm swings evenly up from the thigh, the elbow does not flip
		local p, k = reachB(t), (t - 0.05) / (OFF - 0.05)
		if k > 0 and k < 1 then for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = low[n]:Lerp(up[n], k*k*(3 - 2*k)) end end
		return flip(p, dA(t), dBb(t))
	end
	local function inHand(p) return world(p).RightHand * GRIP * HOLD * p.Handle end
	local from, to = inHand(tossB(OFF)), inHand(tossB(ON))
	local axis, angle = (to.Rotation * from.Rotation:Inverse()):ToAxisAngle()
	if axis.X < 0 then axis, angle = -axis, 2*pi - angle end      -- backward, the way the wrist flicks it
	angle += 2*pi
	local start, stop = from * middle(dA(OFF), dBb(OFF)), to * middle(dA(ON), dBb(ON))
	drawB = function(t)
		local p = tossB(t)
		if t > OFF and t < ON then
			local k = (t - OFF) / (ON - OFF)
			local at = start:Lerp(stop, k) + V(0, HIGH*4*k*(1 - k), 0)
			local turn = CFrame.Angles(0, rad(-64)*sin(pi*k), 0) * CFrame.fromAxisAngle(axis, angle*k) * from.Rotation      -- the wheel leans toward whoever stands behind him
			p.Handle = (world(p).RightHand * GRIP * HOLD):Inverse() * (CFrame.new(at) * turn * CFrame.new(-middle(dA(t), dBb(t))))
		end
		local rest = flip(idleB(0), dA(t), dBb(t))
		if p.Handle and t >= 0.70 then p = lerpPose(p, rest, ease((t - 0.73) / (TD - 0.73))) end
		return p
	end
	end
'''+s[j:]
# kukri: one chop
i=s.index('	-- Draw: ripped out from behind the belt into a backhand'); j=s.index('	-- In the air: low by the hip on the way up, raised to chop',i)
s=s[:i]+'''	-- Draw: ripped out from behind the belt, up over the shoulder and one short chop that stops dead at the belly
	local TD = 18/30
	local drawC = blow(TD, 0.36, { Lf = { {0,0.62}, {0.16,0.62}, {0.27,0.96}, {0.38,0.94}, {0.54,0.62} }, Ly = { {0,0.25}, {0.16,0.25}, {0.215,0.38}, {0.27,0.25}, {0.38,0.25}, {0.46,0.34}, {0.54,0.25} }, Rh = { {0,0}, {0.16,0.2}, {0.28,0.9}, {0.38,0.7}, {0.54,0} },
		dy = { {0,-0.78}, {0.07,-0.92}, {0.18,-0.30}, {0.28,-0.90}, {0.36,-0.86} }, df = { {0,-0.05}, {0.08,-0.10}, {0.18,0}, {0.28,0.24}, {0.36,0.20}, {TD,0} },
		px = { {0,-12}, {0.07,-17}, {0.18,3}, {0.28,-16}, {0.36,-15} }, py = { {0,-28}, {0.07,-34}, {0.18,-28}, {0.28,2} }, cx = { {0,-24}, {0.07,-29}, {0.18,8}, {0.28,-31}, {0.36,-29} }, cy = { {0,-28}, {0.07,-34}, {0.18,-32}, {0.28,12}, {0.36,11} }, cz = { {0,0}, {0.18,-6}, {0.28,4} },
		LAx = { {0,60}, {0.08,72}, {0.18,84}, {0.28,-20}, {0.36,-16} }, LAz = { {0,4}, {0.18,-10}, {0.28,-30} }, LE = { {0,84}, {0.18,44}, {0.28,60} } },
		{ {0, V(1.49,-0.08,0.67)}, {0.06, V(1.75,-0.02,0.11)}, {0.10, V(1.66,0.70,-0.60)}, {0.18, V(1.42,2.10,-0.62)}, {0.23, V(1.10,1.85,-1.20)}, {0.28, V(0.80,0.78,-1.45)}, {0.36, V(0.80,0.74,-1.42)}, {TD, G0} },
		{ {0, V(0.03,0.20,1.40)}, {0.06, V(0.08,-0.36,0.81)}, {0.10, V(0.62,-0.10,0.35)}, {0.18, V(0.35,0.86,0.30)}, {0.23, V(0.10,0.88,-0.46)}, {0.28, V(-0.05,-0.18,-0.98)}, {0.36, V(-0.05,-0.18,-0.98)}, {TD, D0} })

'''+s[j:]
# breakwater: one rising cut
i=s.index("	-- BREAKWATER's draw"); j=s.index('	table.insert(HEFT, { name = "BreakwaterDraw"',i); k=s.index('\n	end })\n',j)+8
s=s[:i]+'''	-- BREAKWATER's draw (the rest of its moves are the sword's): low with the blade trailing, one rising cut through the front that stops
	-- high, and down to the side it is carried on
	local TB = 21/30
	local body = blow(99, 98, { Lf = { {0,0.56}, {0.09,0.56}, {0.20,0.98}, {0.40,0.96}, {0.60,0.56} }, Ly = { {0,0.25}, {0.09,0.25}, {0.145,0.38}, {0.20,0.25}, {0.40,0.25}, {0.50,0.36}, {0.60,0.25} }, Rh = { {0,0}, {0.10,0.2}, {0.22,1}, {0.38,0.8}, {0.60,0} },
		dy = { {0,-0.84}, {0.08,-0.98}, {0.23,-0.20}, {0.36,-0.26}, {0.6,-0.30} }, df = { {0,-0.08}, {0.09,-0.16}, {0.22,0.26}, {0.36,0.20}, {0.6,0} },
		px = { {0,-14}, {0.08,-18}, {0.23,2}, {0.36,0} }, py = { {0,-32}, {0.08,-38}, {0.19,0}, {0.27,12}, {0.36,10} }, cx = { {0,-26}, {0.08,-31}, {0.18,-8}, {0.25,10}, {0.36,7} }, cy = { {0,-36}, {0.08,-44}, {0.18,0}, {0.26,24}, {0.36,21} }, cz = { {0,-3}, {0.08,-6}, {0.25,7} },
		LAx = { {0,60}, {0.09,70}, {0.23,-14}, {0.36,-8} }, LAz = { {0,-8}, {0.23,-48}, {0.36,-42} }, LE = { {0,54}, {0.23,34} } },
		{ {0, V(1.90,0.28,-0.22)}, {0.08, V(1.95,0.25,-0.20)}, {0.12, V(1.65,0.55,-0.85)}, {0.17, V(1.00,1.20,-1.50)}, {0.24, V(0.55,2.15,-1.05)}, {0.36, V(0.55,2.15,-1.00)}, {0.48, V(1.00,1.30,-1.30)}, {0.60, V(1.25,0.60,-0.90)}, {9, V(1.25,0.60,-0.90)} },
		{ {0, V(0.55,0.03,0.82)}, {0.08, V(0.55,0.05,0.82)}, {0.12, V(0.45,-0.12,-0.85)}, {0.17, V(0.05,0.12,-1)}, {0.24, V(-0.38,0.92,-0.10)}, {0.36, V(-0.42,0.90,0)}, {0.48, V(0.10,0.45,-0.88)}, {0.60, V(0.58,-0.12,-0.80)}, {9, V(0.60,-0.15,-0.78)} })
	local low, high = body(0.11), body(0.25)      -- solved, the wrist flips over in the middle of the cut: the arm goes straight from one to the other
	table.insert(HEFT, { name = "BreakwaterDraw", T = TB, prio = A.Action4, point = TIP, fn = function(t)
		local p = body(t)
		if t > 0.11 and t < 0.25 then local k = (t - 0.11) / 0.14 for _, n in { "RightUpperArm", "RightLowerArm", "RightHand" } do p[n] = low[n]:Lerp(high[n], k*k*(3 - 2*k)) end end
		return lerpPose(p, swordIdle(0), ease((t - 0.44) / (TB - 0.44)))      -- home through the front, not through the legs
	end })
'''+s[k:]
open(p,'w',encoding='utf-8',newline='\n').write(s); print('written', len(s))

import runpy; runpy.run_path('insert_aid.py')      # the bandage and the medkit live in the same file
