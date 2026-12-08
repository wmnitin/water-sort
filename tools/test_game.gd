extends SceneTree

const Water := preload("res://scripts/core/water_sort.gd")
const Factory := preload("res://scripts/core/level_factory.gd")

var _failed := 0


func _initialize() -> void:
	_check("pour rules", _pour_rules())
	_check("undo", _undo())
	_check("extra tube", _extra_tube())
	_check("win detection", _win_detection())
	_check("hint", _hint())
	_check("levels 1-300", _levels())
	if _failed == 0:
		print("ALL CHECKS PASSED")
		quit(0)
	else:
		print("CHECKS FAILED: ", _failed)
		quit(1)


func _check(name: String, ok: bool) -> void:
	if ok:
		print("ok ", name)
	else:
		_failed += 1
		print("FAIL ", name)


func _pour_rules() -> bool:
	var game := Water.new()
	game.load_level([[0, 1, 1], [0], [1, 1, 1], []], 4, 1)
	# Different colour on top cannot pour onto red.
	if game.can_pour(0, 1) != 0:
		return false
	# Two yellows pour onto the yellow tube, which has one free slot, so only one fits.
	if game.can_pour(0, 2) != 1:
		return false
	# Onto empty, both yellows fit.
	if game.can_pour(0, 3) != 2:
		return false
	# A finished tube is locked.
	game.load_level([[0, 1], [1, 1, 1, 1], []], 4, 1)
	if game.can_pour(1, 2) != 0:
		return false
	game.load_level([[0, 1, 1], [0], [1, 1, 1], []], 4, 1)
	if game.can_pour(0, 0) != 0:
		return false
	var poured: Dictionary = game.pour(0, 3)
	if not poured["ok"] or int(poured["amount"]) != 2 or int(poured["color"]) != 1:
		return false
	if game.tubes[0] != [0] or game.tubes[3] != [1, 1]:
		return false
	# The red that was buried can now pour onto the other red.
	if game.can_pour(0, 1) != 1:
		return false
	if not game.pour(0, 1)["ok"]:
		return false
	if game.tubes[0] != [] or game.tubes[1] != [0, 0]:
		return false
	# Filling the last slot of a matching tube.
	game.load_level([[2, 2], [2, 2]], 4, 1)
	if game.can_pour(0, 1) != 2:
		return false
	game.pour(0, 1)
	if game.tubes[1] != [2, 2, 2, 2] or not game.is_complete_index(1):
		return false
	return true


func _undo() -> bool:
	var game := Water.new()
	game.load_level([[0, 1], [0], []], 4, 1)
	var start := Water.duplicate_tubes(game.tubes)
	if game.undo():
		return false
	game.pour(0, 2)
	game.pour(0, 1)
	if not game.undo():
		return false
	if game.tubes[0] != [0] or game.tubes[1] != [0]:
		return false
	if not game.undo():
		return false
	if game.tubes != start:
		return false
	if game.undo():
		return false
	return true


func _extra_tube() -> bool:
	var game := Water.new()
	game.load_level([[0, 1], []], 4, 1)
	if not game.add_extra_tube():
		return false
	if game.tubes.size() != 3 or not game.tubes[2].is_empty() or game.extra_left != 0:
		return false
	if game.add_extra_tube():
		return false
	game.pour(0, 2)
	if game.tubes[2].is_empty():
		return false
	if not game.undo():
		return false
	if not game.tubes[2].is_empty():
		return false
	if not game.undo():
		return false
	if game.tubes.size() != 2 or game.extra_left != 1:
		return false
	game.add_extra_tube()
	game.restart()
	if game.tubes.size() != 2 or game.extra_left != 1:
		return false
	return true


func _win_detection() -> bool:
	var game := Water.new()
	game.load_level([[0, 0, 0, 0], [], [1, 1, 1, 1]], 4, 1)
	if not game.is_win():
		return false
	game.load_level([[0, 0, 0], []], 4, 1)
	if game.is_win():
		return false
	game.load_level([[], []], 4, 1)
	if game.is_win():
		return false
	game.load_level([[0, 1, 0, 1], []], 4, 1)
	if game.is_win():
		return false
	game.load_level([[0, 0, 0, 0], [1, 1]], 4, 1)
	if game.is_win():
		return false
	return true


func _hint() -> bool:
	for level in [1, 6, 18]:
		var built: Dictionary = Factory.make(level)
		var state := Water.duplicate_tubes(built["tubes"])
		var cap := int(built["capacity"])
		var guard := 0
		while not Water.is_won(state, cap) and guard < 40:
			var hint: Array = Factory.solve(state, cap, 20)
			if hint.is_empty():
				print("hint missing on level ", level, " after ", guard)
				return false
			var move: Dictionary = hint[0]
			if Water.pour_amount(state, cap, int(move["src"]), int(move["dst"])) <= 0:
				return false
			Water.apply_pour(state, cap, int(move["src"]), int(move["dst"]))
			guard += 1
		if not Water.is_won(state, cap):
			print("hint path did not win level ", level)
			return false
	return true


func _levels() -> bool:
	var previous_colors := 0
	for level in range(1, 301):
		var first: Dictionary = Factory.make(level)
		var second: Dictionary = Factory.make(level)
		if first.is_empty() or second.is_empty():
			print("level ", level, " did not generate")
			return false
		if str(first["tubes"]) != str(second["tubes"]):
			print("level ", level, " is not deterministic")
			return false
		var cap := int(first["capacity"])
		if Water.is_won(first["tubes"], cap):
			print("level ", level, " generated already solved")
			return false
		var spec: Dictionary = Factory.difficulty(level)
		if int(first["colors"]) != int(spec["colors"]):
			print("level ", level, " colour count")
			return false
		if int(first["colors"]) < previous_colors:
			print("level ", level, " difficulty went backwards")
			return false
		previous_colors = int(first["colors"])
		var solution: Array = Factory.solve(first["tubes"], cap, int(first["steps"]) + 6)
		if solution.is_empty() or not Factory._replay_wins(first["tubes"], cap, solution):
			print("level ", level, " solver failed")
			return false
		if level % 50 == 0:
			print("solved through level ", level)
	return true
