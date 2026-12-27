"""Reads combat logs with the parser of Slide Replay and keeps, beside every match, who hit whom in which second, for tools/targets.mjs.
  tools/targets_log.py <empty folder> <folder with the logs>
Writes only into that folder, never into the data of the app. The result holds real names: keep it out of the repository."""
import importlib.machinery, importlib.util, json, os, sys
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
OUT = Path(sys.argv[1]).resolve(); LOGS = Path(sys.argv[2])
os.environ.update({f"SLIDE_REPLAY_{n}": str(OUT / "app" / n.lower()) for n in ("DATA", "LOGS", "VIDEOS")})
sys.dont_write_bytecode = True
def app():
    loader = importlib.machinery.SourceFileLoader("app", str(Path(__file__).resolve().parent.parent / "slide-replay"))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("app", loader)); loader.exec_module(module)
    return module
def seconds(match):
    """target -> second -> attacker -> [damage, absorbed]"""
    out = {}
    for target, hits in match.hits.items():
        if target not in match.players: continue
        rows = defaultdict(lambda: defaultdict(lambda: [0, 0]))
        for t, by, spell, amount, level, crit in hits:
            if by in match.players: rows[int(t)][match.order.index(by)][0] += amount
        out[match.order.index(target)] = rows
    for t, by, target, amount in getattr(match, "soaked", []):
        if target in match.players and by in match.players:
            out.setdefault(match.order.index(target), defaultdict(lambda: defaultdict(lambda: [0, 0])))[int(t)][match.order.index(by)][1] += amount
    return {str(a): {str(s): {str(b): v for b, v in byy.items()} for s, byy in rows.items()} for a, rows in out.items()}
def one(path):
    m = app(); n = 0
    combat = m.Recorder.combat
    def watched(self, when, event, f):
        combat(self, when, event, f)
        if event == "SPELL_ABSORBED" and self.match and self.match.gates:
            if self.player(f[1]) and (int(f[3], 16) ^ int(f[7], 16)) & m.HOSTILE:
                if not hasattr(self.match, "soaked"): self.match.soaked = []
                self.match.soaked.append((when - self.match.gates, self.owners.get(f[1], f[1]), f[5], int(f[-3])))
    m.Recorder.combat = watched
    stored = {}
    record = m.Match.record
    def kept(self, me, end, final):
        found = record(self, me, end, final)
        if self.whole:
            stored[found["id"]] = {"hits": seconds(self), "parts": [seconds(p) for p in self.parts]}
        return found
    m.Match.record = kept
    def write(match):
        nonlocal n
        if match.get("battle"): return
        (OUT / "matches" / f"{match['id']}.json").write_text(json.dumps({**match, **stored.get(match["id"], {})}))
        n += 1
    m.write_match = write
    m.settings = lambda change=None: defaultdict(lambda: False)
    try: m.import_log(Path(path), close=True)
    except Exception as e: return path, n, repr(e)
    return path, n, ""
if __name__ == "__main__":
    (OUT / "matches").mkdir(parents=True, exist_ok=True)
    logs = sorted(LOGS.glob("WoWCombatLog-*.txt"), key=lambda p: -p.stat().st_size)
    with ProcessPoolExecutor(10) as pool:
        for path, n, bad in pool.map(one, logs): print(Path(path).name, n, bad, flush=True)
