# Puts aid.part.luau (bandage and medkit) into 2_clips.luau, in place of the block that is there, or before the bake if there is none.
s = open("2_clips.luau", encoding="utf-8").read().replace("\r\n", "\n"); part = open("aid.part.luau", encoding="utf-8").read()
start, end, before = "---------------------------------------------------------------- first aid: bandage and medkit", "-- FIRST AID END\n\n", "local P = Enum.AnimationPriority\nlocal STEPS"
if start in s: s = s[:s.index(start)] + s[s.index(end) + len(end):]
assert s.count(before) == 1
open("2_clips.luau", "w", encoding="utf-8", newline="\n").write(s.replace(before, part + before))
