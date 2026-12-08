extends SceneTree

const Water := preload("res://scripts/core/water_sort.gd")
const Factory := preload("res://scripts/core/level_factory.gd")
const Campaign := preload("res://scripts/core/campaign.gd")

var _failed := 0


func _initialize() -> void:
	_check("pour rules", _pour_rules())
	_check("undo", _undo())
	_check("extra tube", _extra_tube())
	_check("win detection", _win_detection())
	_check("hint", _hint())
	_check("unlock and stars", _progress_rules())
	_check("difficulty ramp", _ramp())
	_check("levels 1-500", _levels())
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
	var samples: Array = [[0, 1], [0, 8], [1, 10]]
	for sample in samples:
		var built: Dictionary = Factory.make(int(sample[0]), int(sample[1]))
		if built.is_empty():
			return false
		var state := Water.duplicate_tubes(built["tubes"])
		var cap := int(built["capacity"])
		var guard := 0
		while not Water.is_won(state, cap) and guard < 80:
			var hint: Array = Factory.solve(state, cap, 20)
			if hint.is_empty():
				print("hint missing on ", sample, " after ", guard)
				return false
			var move: Dictionary = hint[0]
			if Water.pour_amount(state, cap, int(move["src"]), int(move["dst"])) <= 0:
				return false
			Water.apply_pour(state, cap, int(move["src"]), int(move["dst"]))
			guard += 1
		if not Water.is_won(state, cap):
			print("hint path did not win ", sample)
			return false
	return true


func _progress_rules() -> bool:
	var progress := {}
	if not Campaign.is_scene_unlocked(progress, 0):
		return false
	if Campaign.is_scene_unlocked(progress, 1):
		return false
	if not Campaign.is_level_unlocked(progress, 0, 1):
		return false
	if Campaign.is_level_unlocked(progress, 0, 2):
		return false
	Campaign.record(progress, 0, 1, 1)
	if Campaign.stars_of(progress, 0, 1) != 1:
		return false
	if not Campaign.is_level_unlocked(progress, 0, 2):
		return false
	Campaign.record(progress, 0, 1, 3)
	Campaign.record(progress, 0, 1, 2)
	if Campaign.stars_of(progress, 0, 1) != 3:
		return false
	if Campaign.total_completed(progress) != 1:
		return false
	var nxt := Campaign.next_unplayed(progress)
	if nxt != Vector2i(0, 2):
		return false
	for level in Campaign.LEVELS_PER_SCENE:
		Campaign.record(progress, 0, level + 1, 2)
	if not Campaign.is_scene_unlocked(progress, 1):
		return false
	if Campaign.is_scene_unlocked(progress, 2):
		return false
	if Campaign.scene_completed(progress, 0) != 50:
		return false
	if Campaign.rate(10, 12) != 3:
		return false
	if Campaign.rate(14, 12) != 2:
		return false
	if Campaign.rate(40, 12) != 1:
		return false
	return true


func _ramp() -> bool:
	var prev_start := 0
	var prev_end := 0
	for scene in Campaign.SCENE_COUNT:
		var start := int(Factory.difficulty(scene, 1)["colors"])
		var end := int(Factory.difficulty(scene, 50)["colors"])
		var ramp_start := start
		if scene == 0:
			if start != 3:
				return false
			ramp_start = int(Factory.difficulty(0, 3)["colors"])
		if end < ramp_start:
			print("scene ", scene, " ends below its start")
			return false
		var last := 0
		for level in Campaign.LEVELS_PER_SCENE:
			var colors := int(Factory.difficulty(scene, level + 1)["colors"])
			if colors < last:
				print("scene ", scene, " colour dip at ", level + 1)
				return false
			last = colors
		if scene > 0:
			if ramp_start < prev_start and ramp_start < 12:
				print("scene ", scene, " start went backwards")
				return false
			if end < prev_end:
				print("scene ", scene, " end went backwards")
				return false
			if scene <= 6 and ramp_start >= prev_end:
				print("scene ", scene, " did not restart below the previous end")
				return false
		if scene >= 7 and (ramp_start != 12 or end != 12):
			print("scene ", scene, " should sit on the top plateau")
			return false
		prev_start = ramp_start
		prev_end = end
	return true


func _levels() -> bool:
	var seen := {}
	var first_len: Array[int] = []
	var last_len: Array[int] = []
	first_len.resize(Campaign.SCENE_COUNT)
	last_len.resize(Campaign.SCENE_COUNT)
	for scene in Campaign.SCENE_COUNT:
		for level in Campaign.LEVELS_PER_SCENE:
			var number := level + 1
			var first: Dictionary = Factory.make(scene, number)
			var second: Dictionary = Factory.make(scene, number)
			if first.is_empty() or second.is_empty():
				print("scene ", scene, " level ", number, " did not generate")
				return false
			if str(first["tubes"]) != str(second["tubes"]):
				print("scene ", scene, " level ", number, " is not deterministic")
				return false
			var cap := int(first["capacity"])
			if Water.is_won(first["tubes"], cap):
				print("scene ", scene, " level ", number, " generated already solved")
				return false
			var spec: Dictionary = Factory.difficulty(scene, number)
			if int(first["colors"]) != int(spec["colors"]):
				return false
			var tutorial: bool = scene == 0 and number <= 2
			var touches: int = Factory.adjacency(first["tubes"])
			if tutorial:
				if touches <= 0:
					print("tutorial scene ", scene, " level ", number, " was already fully split")
					return false
			elif touches != 0:
				print("scene ", scene, " level ", number, " adjacency ", touches)
				return false
			if not Factory._replay_wins(first["tubes"], cap, first["known"]):
				print("scene ", scene, " level ", number, " solver path failed")
				return false
			var form := Factory.canonical(first["tubes"])
			if seen.has(form):
				print("duplicate stacks scene ", scene, " level ", number, " matches ", seen[form])
				return false
			seen[form] = "%d:%d" % [scene, number]
			var length := int(first["solution_length"])
			if number == 1:
				first_len[scene] = length
			if number == Campaign.LEVELS_PER_SCENE:
				last_len[scene] = length
			if scene >= 7 and length < int(Factory.difficulty(scene, number)["target_moves"]):
				print("scene ", scene, " level ", number, " solution ", length, " below target")
				return false
		if scene >= 7 and last_len[scene] <= first_len[scene]:
			print("scene ", scene, " L50 ", last_len[scene], " is not harder than L1 ", first_len[scene])
			return false
		print("solved scene ", scene + 1)
	if seen.size() != Campaign.LEVEL_TOTAL:
		print("expected ", Campaign.LEVEL_TOTAL, " unique boards, got ", seen.size())
		return false
	return true
