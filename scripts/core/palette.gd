extends RefCounted
class_name Palette

## Twelve jewel tones. Pattern index matches the colour so the toggle is stable.

const COLORS: Array[Color] = [
	Color("D82E2E"), # crimson
	Color("F36A00"), # amber
	Color("F3FF07"), # gold
	Color("18C967"), # emerald
	Color("2BABB1"), # teal
	Color("2577D5"), # azure
	Color("3113AA"), # violet, shifted toward blue
	Color("B60067"), # magenta
	Color("61D410"), # lime, shifted toward green
	Color("5FCDD9"), # ice
	Color("FFF3F9"), # silver
	Color("6A3B30"), # copper, separated from crimson and amber
]


static func color_of(index: int) -> Color:
	return COLORS[index % COLORS.size()]


static func layers_for(units: Array, capacity: int) -> Array:
	return _paint(_segments(units), capacity)


static func layers_pouring_out(units: Array, capacity: int, removed: float) -> Array:
	var segs := _segments(units)
	var left := removed
	while left > 0.001 and not segs.is_empty():
		var last := segs.size() - 1
		var seg: Dictionary = segs[last]
		var have := float(seg["n"])
		var take := minf(have, left)
		seg["n"] = have - take
		left -= take
		if float(seg["n"]) <= 0.02:
			segs.remove_at(last)
		else:
			segs[last] = seg
	return _paint(segs, capacity)


static func layers_pouring_in(units: Array, capacity: int, color: int, added: float) -> Array:
	var segs := _segments(units)
	if added > 0.001:
		if segs.is_empty() or int(segs.back()["c"]) != color:
			segs.append({"c": color, "n": added})
		else:
			var last := segs.size() - 1
			var seg: Dictionary = segs[last]
			seg["n"] = float(seg["n"]) + added
			segs[last] = seg
	return _paint(segs, capacity)


static func _segments(units: Array) -> Array:
	var segs: Array = []
	for entry in units:
		var color := int(entry)
		if segs.is_empty() or int(segs.back()["c"]) != color:
			segs.append({"c": color, "n": 1.0})
		else:
			var last := segs.size() - 1
			var seg: Dictionary = segs[last]
			seg["n"] = float(seg["n"]) + 1.0
			segs[last] = seg
	return segs


static func _paint(segs: Array, capacity: int) -> Array:
	var layers: Array = []
	var unit := 1.0 / float(capacity)
	for seg in segs:
		layers.append({
			"color": color_of(int(seg["c"])),
			"amount": float(seg["n"]) * unit,
			"pattern": int(seg["c"]) % COLORS.size(),
		})
	return layers
