# wait_quiet.py SECONDS : ends when nobody has played in the open Studio for 50 seconds (another session tests on and off)
import subprocess, sys, os, time, re
end, calm = time.time() + int(sys.argv[1]), 0
while time.time() < end:
    r = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "list.py")], capture_output=True, text=True, timeout=40).stdout.replace("\\", "")
    m = re.findall(r'"mode":"?(\w+)', r); calm = calm + 1 if m == ["Edit"] else 0
    if calm >= 5: print("quiet: Edit for 50 s"); break
    time.sleep(11)
else: print("still busy:", r[:200])
