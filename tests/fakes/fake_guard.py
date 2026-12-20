# The real hotspot guard with pretend devices: no root, no firewall. ~/.devs: "MAC name" per line; ~/.guard keeps its state.
import os, sys
home = os.environ["HOME"]
src = open(home + "/.config/quickshell/inir/scripts/network/inir-hotspot-guard").read().rsplit("\nmain()", 1)[0]
g = {"__name__": "guard", "__doc__": ""}
exec(src, g)
g["HOME"], g["STORE"], g["LOCK"], g["TICK"] = home + "/.guard", home + "/.guard/devices.json", home + "/.guard.lock", 2
os.geteuid = lambda: 0
g["hotspot"] = lambda: ("wlan0", "10.42.0.0/24")
G = g["Guard"]
log = open(home + "/guard.log", "a")
def run(*c, text=None):
    if c[0] != "ip": print(*c, text or "", file=log, flush=True)
    return 0, '{"nftables": []}', ""
g["run"] = run
def look(self):
    import time
    if not os.path.exists(home + "/.hotspot"): return False
    self.joined = {}
    for line in open(home + "/.devs"):
        mac, _, name = line.strip().partition(" ")
        new = mac not in self.known
        d = self.known.setdefault(mac, {**g["fresh"](), "allowed": not self.ask})
        self.joined[mac] = -50; d["host"] = name; d["seen"] = int(time.time())
        if new: d["down"], d["seconds"] = 12_300_000 * len(self.known), 400 * len(self.known)
        if self.online(d): d["down"] += 1_500_000
    return True
G.look = look
g["main"]()
