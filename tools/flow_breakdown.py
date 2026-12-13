#!/usr/bin/env python3
"""Why possession and spacing look the way they do, from tools/ai_flow_probe.gd
logs (complements ai_flow_report.py, which gives the headline numbers).

  python3 tools/flow_breakdown.py build/flow/a.json [b.json ...]

Per log it prints:
- close pairs: in open play, team-mates < 2 m apart - which slot pairs, which
  zone, with the puck carried / loose / with the opponent.
- turnovers: each change of the team carrying the puck, split into a direct
  steal (no loose frame), a loose puck picked up < 8 m away, or a long puck
  (pass, dump or shot travelling > 8 m), and the zone it was lost in.
- losses: every time a carrier stops carrying - nearest opponent (< 1.5 m,
  1.5-3 m, nobody within 3 m) x puck speed (> 10 m/s = pass/shot/dump, slow =
  strip, poke or fumble) - and the median time he had carried it.
Findings 2026-12-12/13: ~70% of close pairs were on a loose puck; carriers
release or lose the puck a median 0.3-0.4 s after getting it; ~20% of losses
have nobody within 3 m (fumbles).
"""
import json, math, sys, collections

def zone(z):
    return 'OZ' if z > 8.5 else 'DZ' if z < -8.5 else 'NZ'

for path in sys.argv[1:]:
    d = json.load(open(path))
    fr = d['frames']
    print('==', path)
    # Close pairs.
    n = c = 0
    pairs, zones, poss = collections.Counter(), collections.Counter(), collections.Counter()
    for f in fr:
        if f['phase'] != 1: continue
        for team in (0, 1):
            m = [(sl, x, z) for t, sl, x, z, vx, vz, ch in f['sk'] if t == team and not ch]
            if len(m) < 4: continue
            n += 1
            best = min(((math.hypot(a[1] - b[1], a[2] - b[2]), a, b) for i, a in enumerate(m) for b in m[i + 1:]), key=lambda t: t[0])
            if best[0] < 2.0:
                c += 1
                a, b = best[1], best[2]
                pairs[tuple(sorted((a[0], b[0])))] += 1
                zones[zone((a[2] + b[2]) / 2 * f['attack'][team])] += 1
                car = f['carrier'][0]
                poss['own' if car == team else ('loose' if car < 0 else 'opp')] += 1
    print(f'  close pairs: {c / max(n, 1) * 100:.0f}% of team-frames; slots {pairs.most_common(4)}; zone {dict(zones)}; puck {dict(poss)}')
    # Turnovers.
    kinds, lost = collections.Counter(), collections.Counter()
    last = last_i = None
    for i, f in enumerate(fr):
        if f['phase'] != 1: last = None; continue
        ct = f['carrier'][0]
        if ct < 0: continue
        if last is not None and ct != last[0]:
            p0, p1 = fr[last_i]['puck'], f['puck']
            travel = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
            kinds['steal' if i - last_i <= 1 else 'long puck >8m' if travel > 8 else 'loose <8m'] += 1
            lost[zone(p1[1] * f['attack'][last[0]])] += 1
        last, last_i = f['carrier'], i
    print(f'  turnovers: {dict(kinds)}; lost in {dict(lost)}')
    # Losses.
    near, hold = collections.Counter(), []
    start = None
    prev = None
    for i, f in enumerate(fr):
        if f['phase'] != 1: prev = None; continue
        c_ = f['carrier']
        if c_[0] >= 0:
            if prev is None or c_ != prev: start = i
            prev = c_
            continue
        if prev is not None and fr[i - 1]['carrier'][0] >= 0:
            pf = fr[i - 1]; team, slot = pf['carrier']
            me = [s for s in pf['sk'] if s[0] == team and s[1] == slot]
            if me:
                me = me[0]
                opp = min(math.hypot(s[2] - me[2], s[3] - me[3]) for s in pf['sk'] if s[0] != team)
                pv = math.hypot(f['puck'][0] - pf['puck'][0], f['puck'][1] - pf['puck'][1]) / max(f['t'] - pf['t'], 1e-6)
                near[('opp<1.5' if opp < 1.5 else 'opp1.5-3' if opp < 3 else 'nobody<3', 'fast' if pv > 10 else 'slow')] += 1
                hold.append((i - start) * (f['t'] - pf['t']))
        prev = None
    hold.sort()
    print(f'  losses: {dict(near)}; median carry {hold[len(hold) // 2] if hold else 0:.2f} s')
