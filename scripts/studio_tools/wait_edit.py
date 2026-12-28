# waits until nobody plays in the open Studio (the user's own Play is never stopped)
import subprocess, sys, os, time, re
for _ in range(int(sys.argv[1]) if len(sys.argv) > 1 else 200):
    r = subprocess.run([sys.executable, os.path.join(os.path.dirname(__file__), "list.py")], capture_output=True, text=True, timeout=40).stdout
    m = re.search(r'"mode":"?(\w+)', r.replace("\\", ""))
    if m and m.group(1) == "Edit": print("Edit now"); break
    time.sleep(12)
else: print("still playing:", r[:300])
