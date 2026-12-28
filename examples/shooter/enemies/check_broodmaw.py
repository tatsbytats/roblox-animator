# Measures the Broodmaw's figures in Edit, on copies. python check_broodmaw.py ["Toss Charge"] [from,to,every] [seconds]
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../scripts"))
from studio import Studio
q = lambda p: "[====[" + open(p, encoding="utf-8").read().replace("\r\n", "\n") + "]====]"
a = sys.argv[1:]
code = f"local ONLY, TRACE, LONG = {('%r' % a[0]) if a and a[0] else 'nil'}, {('{'+a[1]+'}') if len(a)>1 and a[1] else 'nil'}, {a[2] if len(a)>2 else 'nil'}\n"
code += f"local MOBTOOLS, BUGTOOLS, MOVES, FIGURES, RAGDOLLS = {q('MobTools.luau')}, {q('BugTools.luau')}, {q('BroodmawMoves.luau')}, {q('BroodmawFigures.luau')}, {q('Ragdolls.luau')}\n"
s = Studio(os.environ.get("STUDIO"))
print(s.mode()); print(s.lua(code + open("check_broodmaw.luau", encoding="utf-8").read(), "Edit", 110)); s.close()
