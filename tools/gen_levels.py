#!/usr/bin/env python3
"""Deterministic generator and exact BFS solver for Compile Errors: The Dish.

Rules (pure integer grid, row-major):
  0 EMPTY agar, 1 BACTERIA, 2 WALL, 3 INHIBITED (a drop zone; forever blocked).

A drop of a strain is legal on a cell that is not WALL and not INHIBITED and whose
footprint contains at least one BACTERIA cell.  Every non-wall cell in the footprint
becomes INHIBITED.  If no BACTERIA remains the dish is CLEARED and no growth occurs.
Otherwise one growth step runs: every EMPTY cell orthogonally adjacent to a BACTERIA
cell becomes BACTERIA (simultaneous, never into WALL or INHIBITED).

BFS over states gives the exact minimum number of drops (par) up to the depth cap.
The generator only ships levels whose stored solution is that exact BFS witness.
"""
import datetime
import json
import os
import random
import sys
import time

EMPTY, BACT, WALL, INH = 0, 1, 2, 3
CHARS = ".B#"
REV = {".": EMPTY, "B": BACT, "#": WALL, "I": INH}

STRAINS = [
    dict(id="pin", name="THE LARDER PIN", tag="PIN", lab="Doorstep Bench",
         note="A steady five-cell hand: one centre, four arms.",
         footprint=[[0, 0], [-1, 0], [1, 0], [0, -1], [0, 1]]),
    dict(id="ex", name="THE CROSS STREAK", tag="EX", lab="Slant Bench",
         note="Five cells on the diagonals. It reaches corners that a pin misses.",
         footprint=[[0, 0], [-1, -1], [-1, 1], [1, -1], [1, 1]]),
    dict(id="fork", name="THE FORK LINE", tag="FORK", lab="Service Bench",
         note="A tee of four cells: centre, up, left and right.",
         footprint=[[0, 0], [-1, 0], [0, -1], [0, 1]]),
    dict(id="comb", name="THE COMB RAKE", tag="COMB", lab="Larder Bench",
         note="Three cells in a row. Turns a plate sideways with one stroke.",
         footprint=[[0, 0], [0, -1], [0, 1]]),
    dict(id="post", name="THE STANDING POST", tag="POST", lab="Pantry Bench",
         note="Three cells upright. It reads a column from top to bottom.",
         footprint=[[0, 0], [-1, 0], [1, 0]]),
    dict(id="tile", name="THE SEALED TILE", tag="TILE", lab="Cold Room Bench",
         note="A full three-by-three block. Broad, forgiving, late to the table.",
         footprint=[[dr, dc] for dr in (-1, 0, 1) for dc in (-1, 0, 1)]),
    dict(id="hook", name="THE CORNER HOOK", tag="HOOK", lab="Night Bench",
         note="An L of three cells: centre, up and left. Small and exact.",
         footprint=[[0, 0], [-1, 0], [0, -1]]),
    dict(id="wedge", name="THE CORNER WEDGE", tag="WEDGE", lab="Pastry Bench",
         note="A two-by-two square. It settles into a corner and stays.",
         footprint=[[0, 0], [-1, 0], [0, -1], [-1, -1]]),
]
STRAIN_BY_ID = {s["id"]: s for s in STRAINS}

CHAPTERS = [
    dict(id=0, name="THE AGAR BENCH", subtitle="First plates. Small hands, clear rings.", strain="pin", size=4,
         wall=0.10, counts=[0, 3, 12]),
    dict(id=1, name="THE CROSS STREAK", subtitle="Diagonal cuts across a crowded dish.", strain="ex", size=5,
         wall=0.16, counts=[0, 0, 7, 8]),
    dict(id=2, name="THE FORK LINE", subtitle="Three arms and one blind side.", strain="fork", size=5,
         wall=0.16, counts=[0, 0, 5, 10]),
    dict(id=3, name="THE COMB RAKE", subtitle="Long rows, close quarters.", strain="comb", size=6,
         wall=0.26, counts=[0, 0, 0, 9, 6]),
    dict(id=4, name="THE STANDING POST", subtitle="Columns hold the line.", strain="post", size=6,
         wall=0.26, counts=[0, 0, 0, 8, 7]),
    dict(id=5, name="THE SEALED PLATE", subtitle="Three late cultures close the kitchen.", strain="tile", size=6,
         wall=0.24, blocks=[
             dict(strain="tile", counts=[0, 0, 2, 3]),
             dict(strain="hook", counts=[0, 0, 0, 3, 2]),
             dict(strain="wedge", counts=[0, 0, 0, 2, 3]),
         ]),
]
# Chapter VI uses tile, hook and wedge in five-level flights.
CH6_STRAINS = ["tile", "tile", "tile", "tile", "tile", "hook", "hook", "hook", "hook", "hook",
               "wedge", "wedge", "wedge", "wedge", "wedge"]


def footprint_map(n, strain_id):
    offs = STRAIN_BY_ID[strain_id]["footprint"]
    out = []
    for i in range(n * n):
        r, c = divmod(i, n)
        cells = []
        for dr, dc in offs:
            rr, cc = r + dr, c + dc
            if 0 <= rr < n and 0 <= cc < n:
                cells.append(rr * n + cc)
        out.append(cells)
    return out


def parse_cells(text):
    return tuple(REV[ch] for ch in text)


def encode_cells(grid):
    return "".join(CHARS[v] if v in (EMPTY, BACT, WALL) else "#" for v in grid)


def apply_drop(grid, n, fmap, idx):
    """Return (new_grid, cleared, killed, born) or None when the drop is a no-op."""
    if grid[idx] in (WALL, INH):
        return None
    g = list(grid)
    hit = False
    killed = 0
    for j in fmap[idx]:
        v = g[j]
        if v == BACT:
            hit = True
            killed += 1
        if v != WALL:
            g[j] = INH
    if not hit:
        return None
    if BACT not in g:
        return tuple(g), True, killed, 0
    new = g[:]
    born = 0
    for i, v in enumerate(g):
        if v == EMPTY:
            r, c = divmod(i, n)
            if ((r > 0 and g[i - n] == BACT) or (r + 1 < n and g[i + n] == BACT) or
                    (c > 0 and g[i - 1] == BACT) or (c + 1 < n and g[i + 1] == BACT)):
                new[i] = BACT
                born += 1
    return tuple(new), False, killed, born


def solve(grid, n, strain_id, max_depth=4, cap=30000):
    """BFS by drop count. Returns (solution_list, par) or (None, -1)."""
    fmap = footprint_map(n, strain_id)
    inv = [[] for _ in range(n * n)]
    for c, cells in enumerate(fmap):
        for b in cells:
            inv[b].append(c)
    start = tuple(grid)
    if BACT not in start:
        return [], 0
    seen = {start}
    parent = {start: None}
    frontier = [start]
    for depth in range(max_depth):
        nxt = []
        for s in frontier:
            cand = set()
            for b, v in enumerate(s):
                if v == BACT:
                    cand.update(inv[b])
            for i in cand:
                res = apply_drop(s, n, fmap, i)
                if res is None:
                    continue
                ns, cleared, _, _ = res
                if cleared:
                    path = [i]
                    cur = s
                    while parent[cur] is not None:
                        p, move = parent[cur]
                        path.append(move)
                        cur = p
                    path.reverse()
                    return path, depth + 1
                if ns not in seen:
                    seen.add(ns)
                    parent[ns] = (s, i)
                    nxt.append(ns)
                    if len(seen) > cap:
                        return None, -1
        frontier = nxt
        if not frontier:
            break
    return None, -1


def replay(grid, n, strain_id, solution):
    fmap = footprint_map(n, strain_id)
    g = tuple(grid)
    for idx in solution:
        res = apply_drop(g, n, fmap, idx)
        if res is None:
            return None
        g = res[0]
    return g


def random_candidate(rng, n, density, wall_p):
    cells = [EMPTY] * (n * n)
    for i in range(n * n):
        r = rng.random()
        if r < wall_p:
            cells[i] = WALL
        elif r < wall_p + density:
            cells[i] = BACT
    return tuple(cells)


def make_block(rng, n, strain_id, want_counts, wall, cap, max_tries=8000):
    """Find exactly sum(want_counts) boards whose exact BFS par matches the quota."""
    need = {}
    for par, cnt in enumerate(want_counts):
        if cnt:
            need[par] = cnt
    total = sum(need.values())
    accepted = []
    tries = 0
    t0 = time.time()
    while len(accepted) < total and tries < max_tries:
        tries += 1
        roll = rng.random()
        if roll < 0.34:
            density = 0.13
        elif roll < 0.68:
            density = 0.17
        else:
            density = 0.21
        cells = random_candidate(rng, n, density, wall)
        b0 = cells.count(BACT)
        if b0 < 2 or cells.count(EMPTY) < 2:
            continue
        sol, par = solve(cells, n, strain_id, max_depth=4, cap=cap)
        if sol is None or need.get(par, 0) <= 0:
            continue
        g = replay(cells, n, strain_id, sol)
        if g is None or BACT in g:
            raise SystemExit("internal solver replay mismatch")
        accepted.append(dict(cells=cells, strain=strain_id, size=n, par=par, solution=sol))
        need[par] -= 1
    if len(accepted) < total:
        raise SystemExit("block %s/ch%d only generated %d/%d after %d tries" % (
            strain_id, n, len(accepted), total, tries))
    accepted.sort(key=lambda x: (x["par"], x["cells"].count(BACT), x["cells"].count(WALL), x["solution"]))
    return accepted, tries, round(time.time() - t0, 2)


def make_campaign(seed=20261230):
    levels = []
    stats = []
    for ch in CHAPTERS:
        rng = random.Random(seed + 1000 * (ch["id"] + 1))
        n = ch["size"]
        cap = 30000 if n <= 5 else 25000
        out = []
        tries_total = 0
        t0 = time.time()
        if "blocks" in ch:
            for blk in ch["blocks"]:
                acc, tr, _ = make_block(rng, n, blk["strain"], blk["counts"], ch["wall"], cap)
                out += acc
                tries_total += tr
        else:
            acc, tr, _ = make_block(rng, n, ch["strain"], ch["counts"], ch["wall"], cap)
            out += acc
            tries_total = tr
        if len(out) != 15:
            raise SystemExit("chapter %d wrong level count %d" % (ch["id"], len(out)))
        for j, item in enumerate(out):
            lid = ch["id"] * 15 + j
            levels.append(dict(
                id=lid, chapter=ch["id"], slot=j + 1, strain=item["strain"], size=n,
                cells=encode_cells(item["cells"]), par=item["par"], budget=item["par"] + 4,
                solution=item["solution"]))
        stats.append((ch["id"], tries_total, round(time.time() - t0, 2),
                      [(l["strain"], l["par"]) for l in levels[-15:]]))
    return levels, stats


def date_keys():
    keys = []
    d = datetime.date(2026, 1, 1)
    while d.year == 2026:
        keys.append(d.strftime("%m-%d"))
        d += datetime.timedelta(days=1)
    keys.append("02-29")
    # Keep calendar order but put the extra leap key after 02-28 so lookup is stable.
    if "02-29" in keys:
        keys.remove("02-29")
        keys.insert(keys.index("02-28") + 1, "02-29")
    return keys


def make_daily(seed=20261230):
    keys = date_keys()
    assert len(keys) == 366
    out = []
    seen = set()
    for i, key in enumerate(keys):
        rng = random.Random(seed * 7 + i * 131 + 17)
        strain = STRAINS[(i * 3 + 1) % len(STRAINS)]["id"]
        n = 5
        sol = None
        par = -1
        cells = None
        for attempt in range(300):
            density = 0.13 + 0.03 * ((attempt + i) % 4)
            wall_p = 0.14 + 0.04 * ((attempt + i) % 3)
            cand = random_candidate(rng, n, density, wall_p)
            if cand.count(BACT) < 2 or cand.count(EMPTY) < 2:
                continue
            sig = (n, strain, encode_cells(cand))
            if sig in seen:
                continue
            s, p = solve(cand, n, strain, max_depth=3, cap=12000)
            if s is None or p < 2:
                continue
            g = replay(cand, n, strain, s)
            if g is None or BACT in g:
                continue
            sol, par, cells = s, p, cand
            seen.add(sig)
            break
        if sol is None:
            raise SystemExit("daily %s failed after 300 tries" % key)
        out.append(dict(key=key, strain=strain, size=n, cells=encode_cells(cells), par=par,
                        budget=par + 4, solution=sol))
    return out


def main():
    t0 = time.time()
    quick = "--quick" in sys.argv
    levels, stats = make_campaign()
    print("campaign stats:", stats)
    if quick:
        daily = []
    else:
        daily = make_daily()
        print("daily generated:", len(daily), "max par", max(d["par"] for d in daily))
    data = dict(
        meta=dict(title="Compile Errors: The Dish", edition="Compile Errors: Volume II, Book 06",
                  seed=20261230, version="1.0", generated="2026-12-30"),
        strains=STRAINS,
        chapters=[dict(id=c["id"], name=c["name"], subtitle=c["subtitle"], strain=c["strain"], count=15) for c in CHAPTERS],
        levels=levels,
        daily=daily,
    )
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "data", "levels.json")
    with open(out, "w", encoding="ascii", newline="\n") as f:
        json.dump(data, f, separators=(",", ":"), ensure_ascii=True)
        f.write("\n")
    print("wrote", out, os.path.getsize(out), "bytes in %.1fs" % (time.time() - t0))
    pars = [l["par"] for l in levels]
    print("levels", len(levels), "par histogram", {p: pars.count(p) for p in sorted(set(pars))})


if __name__ == "__main__":
    main()