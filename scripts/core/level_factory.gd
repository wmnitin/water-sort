extends RefCounted
class_name LevelFactory

## Deterministic levels for a scene and a level inside it.
## Later levels are single-colour layers only. A search confirms each one.

const Water := preload("res://scripts/core/water_sort.gd")

const SCENE_COUNT := 5
const LEVELS_PER_SCENE := 50


static var _cache: Dictionary = {}
static var _used: Dictionary = {}


static func difficulty(scene: int, level: int) -> Dictionary:
	var tutorial := scene == 0 and level <= 2
	var colors := _color_count(scene, level)
	return {
		"colors": colors,
		"empty": 2,
		"capacity": 4,
		"tutorial": tutorial,
		"target_moves": _target_moves(scene, level),
	}


static func _color_count(scene: int, level: int) -> int:
	# Tutorial stays on three colours. After that each scene climbs, and the next
	# scene starts higher than the previous start but below the previous ending.
	if scene == 0 and level <= 2:
		return 3
	var starts: Array[int] = [5, 6, 7, 8, 9, 10, 11, 12, 12, 12]
	var ends: Array[int] = [8, 9, 10, 11, 12, 12, 12, 12, 12, 12]
	var s := clampi(scene, 0, 9)
	var t := float(level - 1) / float(LEVELS_PER_SCENE - 1)
	if scene == 0:
		t = clampf(float(level - 3) / 47.0, 0.0, 1.0)
	return clampi(int(round(lerpf(float(starts[s]), float(ends[s]), t))), 3, 12)


static func canonical(tubes: Array) -> String:
	return _key(tubes)


static func make(scene: int, level: int) -> Dictionary:
	var id := "%d_%d" % [scene, level]
	if _cache.has(id):
		return _cache[id]
	_fill_through(scene, level)
	return _cache.get(id, {})


static func _fill_through(scene: int, level: int) -> void:
	for earlier in scene:
		for number in LEVELS_PER_SCENE:
			_fill_one(earlier, number + 1)
	for number in level:
		_fill_one(scene, number + 1)


static func _fill_one(scene: int, level: int) -> void:
	var id := "%d_%d" % [scene, level]
	if _cache.has(id):
		return
	var target := _target_moves(scene, level)
	var best: Dictionary = {}
	var best_gap := 100000
	var fallback: Dictionary = {}
	var fallback_len := -1
	for attempt in 90:
		var built := _attempt(scene, level, attempt)
		if built.is_empty():
			continue
		if _used.has(canonical(built["tubes"])):
			continue
		var solution: Array = solve(built["tubes"], int(built["capacity"]))
		if solution.is_empty():
			continue
		if not _replay_wins(built["tubes"], int(built["capacity"]), solution):
			continue
		var length := solution.size()
		built["solution_length"] = length
		built["known"] = solution
		if scene < 7:
			best = built
			break
		if length >= target and length - target < best_gap:
			best = built
			best_gap = length - target
			if best_gap == 0:
				break
		elif length > fallback_len:
			fallback = built
			fallback_len = length
	if best.is_empty():
		best = fallback
	if best.is_empty():
		return
	_used[canonical(best["tubes"])] = id
	_cache[id] = best


static func _target_moves(scene: int, level: int) -> int:
	# Inside the 12-colour band the deal is chosen so the solution keeps climbing.
	if scene < 7:
		return 0
	var t := clampf(float(level - 1) / float(LEVELS_PER_SCENE - 1), 0.0, 1.0)
	var start := 45
	var finish := 48
	if scene == 8:
		start = 46
	elif scene >= 9:
		start = 47
		finish = 49
	return int(round(lerpf(float(start), float(finish), t)))


static func adjacency(tubes: Array) -> int:
	var count := 0
	for tube in tubes:
		for i in range(1, tube.size()):
			if int(tube[i]) == int(tube[i - 1]):
				count += 1
	return count


static func solve(state: Array, capacity: int, _max_depth: int = 16) -> Array:
	if Water.is_won(state, capacity):
		return []
	# Best-first search on the segment heuristic, with hashed states.
	# f = segments, so stacking same colours is expanded before parking on an empty tube.
	var heap: Array = []
	var start := Water.duplicate_tubes(state)
	var nodes: Array = [{"state": start, "parent": -1, "move": {}}]
	_heap_push(heap, _heuristic(start, capacity) * 8, 0, 0)
	var closed := {_key(start): true}
	var expansions := 0
	var limit := 80000
	while not heap.is_empty() and expansions < limit:
		var item: Dictionary = _heap_pop(heap)
		var index: int = int(item["i"])
		var node: Dictionary = nodes[index]
		var current: Array = node["state"]
		expansions += 1
		if Water.is_won(current, capacity):
			return _unwind(nodes, index)
		var g := int(item["g"])
		for move in _ordered_moves(current, capacity):
			var next := Water.duplicate_tubes(current)
			if Water.apply_pour(next, capacity, int(move["src"]), int(move["dst"])) <= 0:
				continue
			var key := _key(next)
			if closed.has(key):
				continue
			closed[key] = true
			nodes.append({
				"state": next,
				"parent": index,
				"move": {"src": int(move["src"]), "dst": int(move["dst"])},
			})
			var h := _heuristic(next, capacity)
			_heap_push(heap, h * 8 + (g + 1), g + 1, nodes.size() - 1)
	return []


static func _unwind(nodes: Array, index: int) -> Array:
	var path: Array = []
	var cursor := index
	while cursor > 0:
		var node: Dictionary = nodes[cursor]
		path.append(node["move"])
		cursor = int(node["parent"])
	path.reverse()
	return path


static func _heap_push(heap: Array, f: int, g: int, index: int) -> void:
	heap.append({"f": f, "g": g, "i": index})
	var n := heap.size() - 1
	while n > 0:
		var parent := (n - 1) >> 1
		if int(heap[parent]["f"]) <= int(heap[n]["f"]):
			break
		var tmp: Dictionary = heap[parent]
		heap[parent] = heap[n]
		heap[n] = tmp
		n = parent


static func _heap_pop(heap: Array) -> Dictionary:
	var top: Dictionary = heap[0]
	var last: Dictionary = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var n := 0
	while true:
		var left := n * 2 + 1
		var right := left + 1
		var smallest := n
		if left < heap.size() and int(heap[left]["f"]) < int(heap[smallest]["f"]):
			smallest = left
		if right < heap.size() and int(heap[right]["f"]) < int(heap[smallest]["f"]):
			smallest = right
		if smallest == n:
			break
		var tmp: Dictionary = heap[n]
		heap[n] = heap[smallest]
		heap[smallest] = tmp
		n = smallest
	return top


static func _attempt(scene: int, level: int, attempt: int) -> Dictionary:
	var spec := difficulty(scene, level)
	var cap := int(spec["capacity"])
	var colors := int(spec["colors"])
	var tutorial: bool = spec["tutorial"]
	var tubes: Array = []
	for color in colors:
		var tube: Array = []
		for _u in cap:
			tube.append(color)
		tubes.append(tube)
	for _e in int(spec["empty"]):
		tubes.append([])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(scene) * 1000003 + int(level) * 10007 + int(attempt) * 7919
	var backward: Array = []
	if tutorial:
		var target := 4 + level
		var guard := 0
		var done := 0
		while done < target and guard < target * 40:
			guard += 1
			var options := _reverse_options(tubes, cap, false, false)
			if options.is_empty():
				break
			var pick: Dictionary = options[rng.randi() % options.size()]
			var k := mini(2, int(pick["k"]))
			_transfer(tubes, int(pick["src"]), int(pick["dst"]), k)
			backward.append({"src": int(pick["dst"]), "dst": int(pick["src"])})
			done += 1
		if done < 3:
			return {}
	else:
		tubes = _dealt_board(colors, cap, int(spec["empty"]), rng)
		backward = []
	if Water.is_won(tubes, cap):
		return {}
	if not tutorial and adjacency(tubes) != 0:
		return {}
	if tutorial and (backward.is_empty() or adjacency(tubes) == 0):
		return {}
	for tube in tubes:
		if Water.is_tube_complete(tube, cap):
			return {}
	if tutorial:
		backward.reverse()
		if not _replay_wins(tubes, cap, backward):
			return {}
	return {
		"scene": scene,
		"level": level,
		"tubes": tubes,
		"capacity": cap,
		"colors": colors,
		"steps": backward.size() if tutorial else colors * 4,
		"known": backward,
		"tutorial": tutorial,
		"adjacency": adjacency(tubes),
	}


static func _dealt_board(colors: int, cap: int, empties: int, rng: RandomNumberGenerator) -> Array:
	var steps: Array[int] = []
	for step in range(1, colors):
		if _gcd(step, colors) == 1:
			steps.append(step)
	var step := steps[rng.randi() % steps.size()]
	var start := rng.randi() % colors
	var seq: Array[int] = []
	for i in colors * cap:
		seq.append(posmod(start + i * step, colors))
	var tubes: Array = []
	for t in colors:
		var tube: Array = []
		for k in cap:
			tube.append(seq[t * cap + k])
		if rng.randi() % 2 == 1:
			tube.reverse()
		tubes.append(tube)
	for _e in empties:
		tubes.append([])
	for i in range(tubes.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = tubes[i]
		tubes[i] = tubes[j]
		tubes[j] = tmp
	return tubes


static func _gcd(a: int, b: int) -> int:
	var x := absi(a)
	var y := absi(b)
	while y != 0:
		var r := x % y
		x = y
		y = r
	return x


static func _singleton_moves(tubes: Array, cap: int) -> Array:
	var options: Array = []
	for s in tubes.size():
		var source: Array = tubes[s]
		if source.size() != 1:
			continue
		for d in tubes.size():
			if d == s or tubes[d].is_empty() or tubes[d].size() >= cap:
				continue
			if int(tubes[d].back()) == int(source[0]):
				continue
			options.append({"src": s, "dst": d})
	return options


static func _reverse_options(tubes: Array, cap: int, unit_only: bool = false, runs_only: bool = false) -> Array:
	# A reverse step moves k of the top colour onto a tube whose top does not match.
	# It is the exact inverse of a later legal pour, including the completed-tube lock.
	# While any tube is still a finished block of one colour, only split those.
	var must_split := false
	for tube in tubes:
		if Water.is_tube_complete(tube, cap):
			must_split = true
			break
	var options: Array = []
	for s in tubes.size():
		if must_split and not Water.is_tube_complete(tubes[s], cap):
			continue
		var source: Array = tubes[s]
		if source.is_empty():
			continue
		var run := Water.top_run(source)
		if runs_only and run < 2:
			continue
		var below := source.size() - run
		for d in tubes.size():
			if d == s:
				continue
			var dest: Array = tubes[d]
			var space := cap - dest.size()
			if space <= 0:
				continue
			var dest_top := -1
			if not dest.is_empty():
				dest_top = int(dest[dest.size() - 1])
			if dest_top == int(source[source.size() - 1]):
				continue
			var max_k := mini(run, space)
			if below > 0:
				max_k = mini(max_k, run - 1)
			if dest.is_empty():
				max_k = mini(max_k, cap - 1)
			if below == 0 and dest.is_empty():
				max_k = mini(max_k, source.size() - 1)
			if max_k < 1:
				continue
			var k := 1 if unit_only else max_k
			options.append({"src": s, "dst": d, "k": k, "run": run})
	return options


static func _transfer(tubes: Array, src: int, dst: int, count: int) -> void:
	var color: int = int(tubes[src][tubes[src].size() - 1])
	for _i in count:
		tubes[src].pop_back()
		tubes[dst].append(color)


static func _replay_wins(state: Array, capacity: int, solution: Array) -> bool:
	var sim := Water.duplicate_tubes(state)
	for move in solution:
		if Water.apply_pour(sim, capacity, int(move["src"]), int(move["dst"])) <= 0:
			return false
	return Water.is_won(sim, capacity)


static func _ordered_moves(state: Array, capacity: int) -> Array:
	var moves: Array = []
	var seen := {}
	for src in state.size():
		for dst in state.size():
			var amount := Water.pour_amount(state, capacity, src, dst)
			if amount <= 0:
				continue
			var sig := "%s>%s" % [_encode(state[src]), _encode(state[dst])]
			if seen.has(sig):
				continue
			seen[sig] = true
			var onto_match := 0
			if not state[dst].is_empty():
				onto_match = 1
			var score := 0
			if onto_match == 0:
				score = 2
			else:
				score = 0
			# Prefer pours that shorten the colour-segment count.
			var before := _segments(state)
			var trial := Water.duplicate_tubes(state)
			Water.apply_pour(trial, capacity, src, dst)
			var after := _segments(trial)
			score += (after - before) * 3
			moves.append({"src": src, "dst": dst, "score": score})
	moves.sort_custom(func(a, b): return int(a["score"]) < int(b["score"]))
	return moves


static func _heuristic(state: Array, _capacity: int) -> int:
	var colors := {}
	for tube in state:
		for color in tube:
			colors[int(color)] = true
	return maxi(0, _segments(state) - colors.size())


static func _segments(state: Array) -> int:
	var count := 0
	for tube in state:
		if tube.is_empty():
			continue
		count += 1
		for i in range(1, tube.size()):
			if int(tube[i]) != int(tube[i - 1]):
				count += 1
	return count


static func _key(state: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for tube in state:
		parts.append(_encode(tube))
	parts.sort()
	return "|".join(parts)


static func _encode(tube: Array) -> String:
	var text := ""
	for color in tube:
		text += char(65 + int(color))
	return text
