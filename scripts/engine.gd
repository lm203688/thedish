extends RefCounted
## Pure rules for Compile Errors: The Dish.
## Grid values: 0 EMPTY agar, 1 BACTERIA, 2 WALL, 3 INHIBITED (drop zone, forever blocked).
## A legal drop covers at least one bacterium; all non-wall footprint cells become INHIBITED.
## If bacteria remain, one simultaneous orthogonal growth step runs into EMPTY cells only.

const EMPTY := 0
const BACT := 1
const WALL := 2
const INH := 3

const RATING_CLEAN := "CLEAN PLATE"
const RATING_STEADY := "STEADY PLATE"
const RATING_FULL := "FULL PLATE"


static func decode_cells(text: String) -> Array:
	var out: Array = []
	for i in range(text.length()):
		var ch: String = text.substr(i, 1)
		if ch == "B":
			out.append(BACT)
		elif ch == "#":
			out.append(WALL)
		else:
			out.append(EMPTY)
	return out


static func encode_cells(grid: Array) -> String:
	var s := ""
	for v in grid:
		var n: int = int(v)
		if n == BACT:
			s += "B"
		elif n == WALL:
			s += "#"
		else:
			s += "."
	return s


static func initial_grid(level: Dictionary) -> Array:
	return decode_cells(str(level.get("cells", "")))


static func bacteria_count(grid: Array) -> int:
	var n := 0
	for v in grid:
		if int(v) == BACT:
			n += 1
	return n


static func is_cleared(grid: Array) -> bool:
	return bacteria_count(grid) == 0


static func footprint_cells(strain: Dictionary, n: int, idx: int) -> Array:
	var out: Array = []
	if idx < 0 or idx >= n * n:
		return out
	var r: int = idx / n
	var c: int = idx % n
	var fp: Array = strain.get("footprint", [])
	for pair in fp:
		var dr: int = int(pair[0])
		var dc: int = int(pair[1])
		var rr: int = r + dr
		var cc: int = c + dc
		if rr >= 0 and rr < n and cc >= 0 and cc < n:
			out.append(rr * n + cc)
	return out


static func is_legal_drop(grid: Array, strain: Dictionary, n: int, idx: int) -> bool:
	if idx < 0 or idx >= n * n:
		return false
	var v: int = int(grid[idx])
	if v != EMPTY and v != BACT:
		return false
	var fp: Array = footprint_cells(strain, n, idx)
	for j in fp:
		if int(grid[int(j)]) == BACT:
			return true
	return false


static func legal_drop_count(grid: Array, strain: Dictionary, n: int) -> int:
	var cnt := 0
	for i in range(n * n):
		if is_legal_drop(grid, strain, n, i):
			cnt += 1
	return cnt


static func grow_step(grid: Array, n: int) -> Array:
	var out: Array = grid.duplicate()
	for i in range(n * n):
		if int(grid[i]) != EMPTY:
			continue
		var r: int = i / n
		var c: int = i % n
		var touches := false
		if r > 0 and int(grid[i - n]) == BACT:
			touches = true
		if r + 1 < n and int(grid[i + n]) == BACT:
			touches = true
		if c > 0 and int(grid[i - 1]) == BACT:
			touches = true
		if c + 1 < n and int(grid[i + 1]) == BACT:
			touches = true
		if touches:
			out[i] = BACT
	return out


static func apply_drop(grid: Array, strain: Dictionary, n: int, idx: int) -> Dictionary:
	## Returns {ok, grid, cleared, killed, born, reason}. Never mutates the input grid.
	if is_cleared(grid):
		return {"ok": false, "grid": grid.duplicate(), "cleared": true, "killed": 0, "born": 0, "reason": "cleared"}
	if idx < 0 or idx >= n * n:
		return {"ok": false, "grid": grid.duplicate(), "cleared": false, "killed": 0, "born": 0, "reason": "range"}
	var v: int = int(grid[idx])
	if v == WALL:
		return {"ok": false, "grid": grid.duplicate(), "cleared": false, "killed": 0, "born": 0, "reason": "wall"}
	if v == INH:
		return {"ok": false, "grid": grid.duplicate(), "cleared": false, "killed": 0, "born": 0, "reason": "inhibited"}
	var fp: Array = footprint_cells(strain, n, idx)
	var killed := 0
	for j in fp:
		if int(grid[int(j)]) == BACT:
			killed += 1
	if killed == 0:
		return {"ok": false, "grid": grid.duplicate(), "cleared": false, "killed": 0, "born": 0, "reason": "no_contact"}
	var post: Array = grid.duplicate()
	for j in fp:
		if int(post[int(j)]) != WALL:
			post[int(j)] = INH
	if bacteria_count(post) == 0:
		return {"ok": true, "grid": post, "cleared": true, "killed": killed, "born": 0, "reason": ""}
	var before_growth: int = bacteria_count(post)
	var grown: Array = grow_step(post, n)
	var born: int = bacteria_count(grown) - before_growth
	return {"ok": true, "grid": grown, "cleared": false, "killed": killed, "born": born, "reason": ""}


static func replay_solution(level: Dictionary, strain: Dictionary) -> Dictionary:
	var n: int = int(level.get("size", 5))
	var grid: Array = initial_grid(level)
	var sol: Array = level.get("solution", [])
	var steps: Array = []
	for idx in sol:
		var res: Dictionary = apply_drop(grid, strain, n, int(idx))
		if not bool(res["ok"]):
			return {"ok": false, "grid": grid, "steps": steps, "reason": str(res["reason"])}
		grid = res["grid"]
		steps.append(res)
	return {"ok": is_cleared(grid), "grid": grid, "steps": steps, "reason": ""}


static func rating_for(drops: int, par: int) -> String:
	if drops <= par:
		return RATING_CLEAN
	if drops <= par + 2:
		return RATING_STEADY
	return RATING_FULL


static func rating_rank(r: String) -> int:
	if r == RATING_CLEAN:
		return 3
	if r == RATING_STEADY:
		return 2
	if r == RATING_FULL:
		return 1
	return 0


static func first_unsolved(levels: Array, solved: Dictionary) -> int:
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		if not bool(solved.get(str(int(lv.get("id", i))), false)):
			return i
	return 0


static func first_unsolved_in_chapter(levels: Array, solved: Dictionary, chapter: int) -> int:
	var first_in_ch := -1
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		if int(lv.get("chapter", -1)) != chapter:
			continue
		if first_in_ch < 0:
			first_in_ch = i
		if not bool(solved.get(str(int(lv.get("id", i))), false)):
			return i
	return first_in_ch if first_in_ch >= 0 else 0


static func count_solved(levels: Array, solved: Dictionary) -> int:
	var n := 0
	for lv in levels:
		if bool(solved.get(str(int((lv as Dictionary).get("id", -1))), false)):
			n += 1
	return n


static func level_by_id(levels: Array, id: int) -> int:
	for i in range(levels.size()):
		if int((levels[i] as Dictionary).get("id", -1)) == id:
			return i
	return -1