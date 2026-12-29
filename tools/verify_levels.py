#!/usr/bin/env python3
"""Independent verification of data/levels.json for Compile Errors: The Dish.

This file deliberately re-implements the rule and a breadth-first minimum-drop
search without importing gen_levels.py. It checks:
  * 90 campaign levels in 6 chapters of 15, 366 daily dishes, ASCII-only strings
  * every stored solution replays to zero bacteria in exactly par drops
  * no prefix of a stored solution clears early
  * an independent BFS finds the same minimum drop count for every campaign level
  * every campaign strain is one of the 8 codex entries and all 8 appear
"""
import datetime
import json
import os
import sys
import time

E, B, W, I = 0, 1, 2, 3
CH = ".B#"
OFF = {
    "pin": ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)),
    "ex": ((0, 0), (-1, -1), (-1, 1), (1, -1), (1, 1)),
    "fork": ((0, 0), (-1, 0), (0, -1), (0, 1)),
    "comb": ((0, 0), (0, -1), (0, 1)),
    "post": ((0, 0), (-1, 0), (1, 0)),
    "tile": tuple((dr, dc) for dr in (-1, 0, 1) for dc in (-1, 0, 1)),
    "hook": ((0, 0), (-1, 0), (0, -1)),
    "wedge": ((0, 0), (-1, 0), (0, -1), (-1, -1)),
}


def decode(text):
    return [B if c == "B" else W if c == "#" else E for c in text]


def foot(n, sid, idx):
    r, c = divmod(idx, n)
    out = []
    for dr, dc in OFF[sid]:
        rr, cc = r + dr, c + dc
        if 0 <= rr < n and 0 <= cc < n:
            out.append(rr * n + cc)
    return out


def step(grid, n, sid, idx):
    if grid[idx] in (W, I):
        return None
    cells = foot(n, sid, idx)
    if not any(grid[j] == B for j in cells):
        return None
    g = list(grid)
    for j in cells:
        if g[j] != W:
            g[j] = I
    if B not in g:
        return tuple(g), True
    out = g[:]
    for j in range(n * n):
        if g[j] != E:
            continue
        r, c = divmod(j, n)
        if ((r and g[j - n] == B) or (r + 1 < n and g[j + n] == B) or
                (c and g[j - 1] == B) or (c + 1 < n and g[j + 1] == B)):
            out[j] = B
    return tuple(out), False


def min_drops(text, n, sid, limit=4, cap=40000):
    start = tuple(decode(text))
    if B not in start:
        return 0
    seen = {start}
    level = [start]
    for d in range(1, limit + 1):
        nxt = []
        for s in level:
            moves = set()
            for i, v in enumerate(s):
                if v == B:
                    for c in range(n * n):
                        if i in foot(n, sid, c):
                            moves.add(c)
            for m in moves:
                res = step(s, n, sid, m)
                if res is None:
                    continue
                if res[1]:
                    return d
                if res[0] not in seen:
                    seen.add(res[0])
                    nxt.append(res[0])
                    if len(seen) > cap:
                        return -1
        level = nxt
        if not level:
            break
    return -1


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = os.path.join(root, "data", "levels.json")
    raw = open(path, "rb").read()
    assert all(b < 128 for b in raw), "levels.json must be ASCII"
    data = json.loads(raw.decode("ascii"))
    ids = {s["id"] for s in data["strains"]}
    assert ids == set(OFF), ids
    for s in data["strains"]:
        got = [tuple(x) for x in s["footprint"]]
        assert tuple(got) == OFF[s["id"]], s["id"]
    levels = data["levels"]
    assert len(levels) == 90
    assert len(data["chapters"]) == 6
    assert [c["id"] for c in data["chapters"]] == list(range(6))
    errors = []
    seen_strains = set()
    t0 = time.time()
    for i, lv in enumerate(levels):
        if lv["id"] != i or lv["chapter"] != i // 15:
            errors.append("bad id/chapter at %d" % i)
        n = lv["size"]
        text = lv["cells"]
        sid = lv["strain"]
        seen_strains.add(sid)
        if len(text) != n * n or set(text) - set(".B#"):
            errors.append("bad cells %d" % i)
            continue
        g = tuple(decode(text))
        if g.count(B) < 2:
            errors.append("too few bacteria %d" % i)
        if lv["budget"] != lv["par"] + 4:
            errors.append("budget %d" % i)
        sol = lv["solution"]
        if len(sol) != lv["par"]:
            errors.append("solution length != par at %d" % i)
        for k, mv in enumerate(sol):
            res = step(g, n, sid, mv)
            if res is None:
                errors.append("illegal stored move %d step %d" % (i, k))
                break
            g, cleared = res
            if cleared and k != len(sol) - 1:
                errors.append("early clear at %d step %d" % (i, k))
        if g.count(B) != 0:
            errors.append("stored solution does not clear %d" % i)
        m = min_drops(text, n, sid, limit=min(lv["par"], 4), cap=40000)
        if m != lv["par"]:
            errors.append("par mismatch %d stored %d bfs %d" % (i, lv["par"], m))
    daily = data["daily"]
    assert len(daily) == 366
    keys = [d["key"] for d in daily]
    if len(set(keys)) != 366:
        errors.append("daily keys not unique")
    for j, lv in enumerate(daily):
        sid = lv["strain"]
        n = lv["size"]
        g = tuple(decode(lv["cells"]))
        sol = lv["solution"]
        if len(sol) != lv["par"] or lv["budget"] != lv["par"] + 4:
            errors.append("daily par/budget %d" % j)
        for mv in sol:
            res = step(g, n, sid, mv)
            if res is None:
                errors.append("daily illegal move %d" % j)
                break
            g = res[0]
        if g.count(B) != 0:
            errors.append("daily not cleared %d" % j)
    if seen_strains != ids:
        errors.append("campaign strains missing: %s" % sorted(ids - seen_strains))
    if errors:
        print("VERIFY FAIL")
        for e in errors[:30]:
            print(" -", e)
        sys.exit(1)
    pars = [l["par"] for l in levels]
    print("VERIFY PASS: 90 levels, 366 daily; par histogram %s; independent BFS matched all 90; %.1fs" % (
        {p: pars.count(p) for p in sorted(set(pars))}, time.time() - t0))


if __name__ == "__main__":
    main()