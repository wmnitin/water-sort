extends RefCounted
class_name WaterSort

## Pour rules for Lumina Vials.
## A tube is an array of colour ids, bottom to top. The last entry is the top.

var capacity: int = 4
var tubes: Array = []
var extra_left: int = 1
var initial_extra: int = 1
var initial_tubes: Array = []
var undo_stack: Array = []


func load_level(level_tubes: Array, cap: int, extra: int) -> void:
	capacity = cap
	tubes = duplicate_tubes(level_tubes)
	initial_tubes = duplicate_tubes(level_tubes)
	extra_left = extra
	initial_extra = extra
	undo_stack.clear()


static func duplicate_tubes(src: Array) -> Array:
	var out: Array = []
	for tube in src:
		var copy: Array = []
		for color in tube:
			copy.append(int(color))
		out.append(copy)
	return out


static func top_run(tube: Array) -> int:
	if tube.is_empty():
		return 0
	var color: int = int(tube[tube.size() - 1])
	var count := 0
	for i in range(tube.size() - 1, -1, -1):
		if int(tube[i]) != color:
			break
		count += 1
	return count


static func is_tube_complete(tube: Array, cap: int) -> bool:
	if tube.size() != cap or tube.is_empty():
		return false
	var color: int = int(tube[0])
	for entry in tube:
		if int(entry) != color:
			return false
	return true


static func pour_amount(state: Array, cap: int, src: int, dst: int) -> int:
	if src == dst or src < 0 or dst < 0 or src >= state.size() or dst >= state.size():
		return 0
	var source: Array = state[src]
	var target: Array = state[dst]
	if source.is_empty():
		return 0
	if is_tube_complete(source, cap):
		return 0
	var space := cap - target.size()
	if space <= 0:
		return 0
	var color: int = int(source[source.size() - 1])
	if not target.is_empty() and int(target[target.size() - 1]) != color:
		return 0
	return mini(top_run(source), space)


static func apply_pour(state: Array, cap: int, src: int, dst: int) -> int:
	var amount := pour_amount(state, cap, src, dst)
	if amount <= 0:
		return 0
	var color: int = int(state[src][state[src].size() - 1])
	for _i in amount:
		state[src].pop_back()
		state[dst].append(color)
	return amount


static func is_won(state: Array, cap: int) -> bool:
	var any := false
	for tube in state:
		if tube.is_empty():
			continue
		any = true
		if not is_tube_complete(tube, cap):
			return false
	return any


func can_pour(src: int, dst: int) -> int:
	return pour_amount(tubes, capacity, src, dst)


func pour(src: int, dst: int) -> Dictionary:
	var amount := can_pour(src, dst)
	if amount <= 0:
		return {"ok": false, "amount": 0, "color": -1}
	var color: int = int(tubes[src][tubes[src].size() - 1])
	_push_undo()
	apply_pour(tubes, capacity, src, dst)
	return {"ok": true, "amount": amount, "color": color}


func undo() -> bool:
	if undo_stack.is_empty():
		return false
	var snap: Dictionary = undo_stack.pop_back()
	tubes = snap["tubes"]
	extra_left = int(snap["extra_left"])
	return true


func add_extra_tube() -> bool:
	if extra_left <= 0:
		return false
	_push_undo()
	tubes.append([])
	extra_left -= 1
	return true


func restart() -> void:
	tubes = duplicate_tubes(initial_tubes)
	extra_left = initial_extra
	undo_stack.clear()


func is_win() -> bool:
	return is_won(tubes, capacity)


func is_complete_index(index: int) -> bool:
	return is_tube_complete(tubes[index], capacity)


func _push_undo() -> void:
	undo_stack.append({
		"tubes": duplicate_tubes(tubes),
		"extra_left": extra_left,
	})
