extends RefCounted
class_name Campaign

## Five scenes of 50 levels, plus unlock and star rules. Pure data, no scene tree.

const SCENE_COUNT := 10
const LEVELS_PER_SCENE := 50
const LEVEL_TOTAL := 500

## One entry per scene. Add a row here to ship another world.
## ambience selects the particle and wash preset in SceneAmbience.
const SCENES: Array[Dictionary] = [
	{
		"name": "Fire",
		"blurb": "Embers in a black hearth",
		"ambience": "fire",
		"accent": Color("E07040"),
		"bg_top": Color("100604"),
		"bg_mid": Color("1A0A06"),
		"bg_bot": Color("0C0504"),
		"orb_a": Color(0.45, 0.12, 0.03, 0.45),
		"orb_b": Color(0.25, 0.06, 0.02, 0.35),
		"orb_c": Color(0.35, 0.14, 0.02, 0.22),
	},
	{
		"name": "Water",
		"blurb": "A deep blue well",
		"ambience": "water",
		"accent": Color("4AA8E0"),
		"bg_top": Color("03101C"),
		"bg_mid": Color("041828"),
		"bg_bot": Color("020C16"),
		"orb_a": Color(0.05, 0.18, 0.38, 0.5),
		"orb_b": Color(0.02, 0.10, 0.22, 0.4),
		"orb_c": Color(0.08, 0.22, 0.36, 0.22),
	},
	{
		"name": "Sand",
		"blurb": "Dusk over the dunes",
		"ambience": "sand",
		"accent": Color("D2A15A"),
		"bg_top": Color("120E08"),
		"bg_mid": Color("1A140A"),
		"bg_bot": Color("0E0A06"),
		"orb_a": Color(0.32, 0.18, 0.05, 0.35),
		"orb_b": Color(0.18, 0.10, 0.04, 0.3),
		"orb_c": Color(0.28, 0.16, 0.05, 0.18),
	},
	{
		"name": "Snow",
		"blurb": "Cold navy and quiet flakes",
		"ambience": "snow",
		"accent": Color("C9D6E8"),
		"bg_top": Color("070B14"),
		"bg_mid": Color("0A1220"),
		"bg_bot": Color("060910"),
		"orb_a": Color(0.16, 0.20, 0.32, 0.4),
		"orb_b": Color(0.08, 0.12, 0.22, 0.35),
		"orb_c": Color(0.20, 0.24, 0.32, 0.16),
	},
	{
		"name": "Rain",
		"blurb": "Storm slate and glass",
		"ambience": "rain",
		"accent": Color("8AA0B8"),
		"bg_top": Color("0A0C10"),
		"bg_mid": Color("10141C"),
		"bg_bot": Color("080A0E"),
		"orb_a": Color(0.12, 0.16, 0.22, 0.4),
		"orb_b": Color(0.06, 0.08, 0.12, 0.35),
		"orb_c": Color(0.14, 0.16, 0.20, 0.18),
	},
	{
		"name": "Forest",
		"blurb": "Dark green, slow fireflies",
		"ambience": "forest",
		"accent": Color("7CB87A"),
		"bg_top": Color("06110A"),
		"bg_mid": Color("0A1A10"),
		"bg_bot": Color("040C08"),
		"orb_a": Color(0.06, 0.22, 0.10, 0.4),
		"orb_b": Color(0.04, 0.12, 0.06, 0.32),
		"orb_c": Color(0.16, 0.22, 0.06, 0.16),
	},
	{
		"name": "Autumn",
		"blurb": "Amber dark and falling leaves",
		"ambience": "autumn",
		"accent": Color("D4843C"),
		"bg_top": Color("140C06"),
		"bg_mid": Color("1C1208"),
		"bg_bot": Color("100A04"),
		"orb_a": Color(0.36, 0.14, 0.03, 0.38),
		"orb_b": Color(0.20, 0.08, 0.03, 0.3),
		"orb_c": Color(0.28, 0.10, 0.04, 0.16),
	},
	{
		"name": "Blossom",
		"blurb": "Dusky plum and petals",
		"ambience": "blossom",
		"accent": Color("E090B0"),
		"bg_top": Color("140810"),
		"bg_mid": Color("1C0C16"),
		"bg_bot": Color("10060C"),
		"orb_a": Color(0.36, 0.10, 0.22, 0.35),
		"orb_b": Color(0.18, 0.06, 0.14, 0.28),
		"orb_c": Color(0.28, 0.12, 0.18, 0.16),
	},
	{
		"name": "Aurora",
		"blurb": "Night and slow colour bands",
		"ambience": "aurora",
		"accent": Color("7DDCB0"),
		"bg_top": Color("050814"),
		"bg_mid": Color("08101C"),
		"bg_bot": Color("04060E"),
		"orb_a": Color(0.05, 0.22, 0.18, 0.35),
		"orb_b": Color(0.12, 0.08, 0.28, 0.3),
		"orb_c": Color(0.04, 0.16, 0.14, 0.16),
	},
	{
		"name": "Galaxy",
		"blurb": "Deep space, faint nebula",
		"ambience": "galaxy",
		"accent": Color("B7A6F0"),
		"bg_top": Color("070612"),
		"bg_mid": Color("0C0A1A"),
		"bg_bot": Color("05040C"),
		"orb_a": Color(0.20, 0.10, 0.36, 0.4),
		"orb_b": Color(0.08, 0.10, 0.28, 0.32),
		"orb_c": Color(0.16, 0.08, 0.22, 0.18),
	},
]


static func scene_def(scene: int) -> Dictionary:
	return SCENES[clampi(scene, 0, SCENE_COUNT - 1)]


static func key(scene: int, level: int) -> String:
	return "%d_%d" % [scene, level]


static func stars_of(progress: Dictionary, scene: int, level: int) -> int:
	return int(progress.get(key(scene, level), 0))


static func is_scene_unlocked(progress: Dictionary, scene: int) -> bool:
	if scene <= 0:
		return true
	if scene >= SCENE_COUNT:
		return false
	return scene_completed(progress, scene - 1) >= LEVELS_PER_SCENE


static func is_level_unlocked(progress: Dictionary, scene: int, level: int) -> bool:
	if level < 1 or level > LEVELS_PER_SCENE:
		return false
	if not is_scene_unlocked(progress, scene):
		return false
	if level == 1:
		return true
	return stars_of(progress, scene, level - 1) > 0


static func scene_completed(progress: Dictionary, scene: int) -> int:
	var count := 0
	for level in LEVELS_PER_SCENE:
		if stars_of(progress, scene, level + 1) > 0:
			count += 1
	return count


static func total_completed(progress: Dictionary) -> int:
	var count := 0
	for scene in SCENE_COUNT:
		count += scene_completed(progress, scene)
	return count


static func record(progress: Dictionary, scene: int, level: int, stars: int) -> void:
	var earned := clampi(stars, 1, 3)
	var prev := stars_of(progress, scene, level)
	progress[key(scene, level)] = maxi(prev, earned)


static func next_unplayed(progress: Dictionary) -> Vector2i:
	for scene in SCENE_COUNT:
		if not is_scene_unlocked(progress, scene):
			break
		for level in LEVELS_PER_SCENE:
			if stars_of(progress, scene, level + 1) == 0:
				return Vector2i(scene, level + 1)
	return Vector2i(SCENE_COUNT - 1, LEVELS_PER_SCENE)


static func rate(moves: int, par: int) -> int:
	var goal := maxi(par, 1)
	if moves <= goal:
		return 3
	if moves <= goal + maxi(2, int(ceili(float(goal) * 0.4))):
		return 2
	return 1
