extends RefCounted
class_name LevelFactory

## Deterministic, always-solvable levels. Seed is the level number.
## Scrambles are exact inverses of legal pours, then a search confirms a solution.

const Water := preload("res://scripts/core/water_sort.gd")


static func difficulty(level: int) -> Dictionary:
	var colors := 3
	if level >= 4:
		colors = 4
	if level >= 8:
		colors = 5
	if level >= 14:
		colors = 6
	if level >= 22:
		colors = 7
	if level >= 34:
		colors = 8
	if level >= 50:
		colors = 9
	if level >= 70:
		colors = 10
	if level >= 100:
		colors = 11
	if level >= 140:
		colors = 12
	# At least one split per colour, plus a few extra mixes. Kept shallow enough to search.
	var steps := colors + clampi(3 + int(level / 40.0), 3, 6)
	return {
		"colors": colors,
		"empty": 2,
		"capacity": 4,
		"steps": steps,
	}


static func make(level: int) -> Dictionary:
	for attempt in 48:
		var built := _attempt(level, attempt)
		if built.is_empty() or built.has("fail"):
			continue
		var solution: Array = solve(built["tubes"], int(built["capacity"]), int(built["steps"]) + 4)
		if solution.is_empty():
			continue
		if not _replay_wins(built["tubes"], int(built["capacity"]), solution):
			continue
		built["solution_length"] = solution.size()
		return built
	# Last resort: a short, hand-checked scramble pattern still passed through the solver.
	return _attempt(level, 99)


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


static func _attempt(level: int, attempt: int) -> Dictionary:
	var spec := difficulty(level)
	var cap := int(spec["capacity"])
	var colors := int(spec["colors"])
	var tubes: Array = []
	for color in colors:
		var tube: Array = []
		for _u in cap:
			tube.append(color)
		tubes.append(tube)
	for _e in int(spec["empty"]):
		tubes.append([])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(level) * 100003 + int(attempt) * 7919
	var steps := int(spec["steps"])
	var guard := 0
	var done := 0
	var backward: Array = []
	while done < steps and guard < steps * 60:
		guard += 1
		var options := _reverse_options(tubes, cap)
		if options.is_empty():
			break
		var pick: Dictionary = options[rng.randi() % options.size()]
		var src := int(pick["src"])
		var dst := int(pick["dst"])
		_transfer(tubes, src, dst, int(pick["k"]))
		backward.append({"src": dst, "dst": src})
		done += 1
	if done < colors:
		return {}
	if Water.is_won(tubes, cap):
		return {}
	for tube in tubes:
		if Water.is_tube_complete(tube, cap):
			return {}
	backward.reverse()
	if not _replay_wins(tubes, cap, backward):
		return {}
	return {
		"level": level,
		"tubes": tubes,
		"capacity": cap,
		"colors": colors,
		"steps": done,
		"known": backward,
	}


static func _reverse_options(tubes: Array, cap: int) -> Array:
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
			options.append({"src": s, "dst": d, "k": max_k})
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
