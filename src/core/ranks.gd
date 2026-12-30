class_name Ranks
## Overall career ranks and a separate title ladder for every assignment.

const Config := preload("res://src/core/rank_config.gd")
static var _textures := {}

## Experience needed in one assignment for each of its six titles.
const GAME_STEPS := [0, 300, 1200, 3000, 6000, 10000]

## Skill titles for one assignment. They deliberately use no rank words, so they are never mistaken for a rank.
const GAME_TITLES := {
	"checkpoint": ["Checkpoint Rookie", "Checkpoint Apprentice", "Checkpoint Skilled", "Checkpoint Veteran", "Checkpoint Expert", "Checkpoint Master"],
	"zombie": ["Gate Rookie", "Gate Apprentice", "Gate Skilled", "Gate Veteran", "Gate Expert", "Gate Master"],
	"border": ["Border Rookie", "Border Apprentice", "Border Skilled", "Border Veteran", "Border Expert", "Border Master"],
	"quarantine": ["Health Rookie", "Health Apprentice", "Health Skilled", "Health Veteran", "Health Expert", "Health Master"],
	"prison": ["Jail Rookie", "Jail Apprentice", "Jail Skilled", "Jail Veteran", "Jail Expert", "Jail Master"],
	"evac": ["Rescue Rookie", "Rescue Apprentice", "Rescue Skilled", "Rescue Veteran", "Rescue Expert", "Rescue Master"],
	"night": ["Watch Rookie", "Watch Apprentice", "Watch Skilled", "Watch Veteran", "Watch Expert", "Watch Master"],
	"supply": ["Supply Rookie", "Supply Apprentice", "Supply Skilled", "Supply Veteran", "Supply Expert", "Supply Master"],
}

static func index_of(xp: int) -> int:
	var at := 0
	for i in Config.count():
		if xp >= xp_for(i):
			at = i
	return at

static func xp_for(id: int) -> int:
	return Config.TABLE[id][1]

static func name_of(id: int) -> String:
	return Config.TABLE[id][0]

static func division_of(id: int) -> String:
	return Config.rank(id).division

static func game_index(xp: int) -> int:
	var at := 0
	for i in GAME_STEPS.size():
		if xp >= GAME_STEPS[i]:
			at = i
	return at

static func title() -> String:
	return name_of(index_of(Save.data.xp))

static func game_title(game: String) -> String:
	return GAME_TITLES[game][game_index(Save.data.games[game].xp)]

## 0..1 towards the next overall rank (1 at the top).
static func progress() -> float:
	var i := index_of(Save.data.xp)
	if i >= Config.count() - 1:
		return 1.0
	return float(Save.data.xp - xp_for(i)) / float(xp_for(i + 1) - xp_for(i))

static func next_text() -> String:
	var i := index_of(Save.data.xp)
	if i >= Config.count() - 1:
		return "Highest rank reached"
	return "%d XP to %s" % [xp_for(i + 1) - Save.data.xp, name_of(i + 1)]

## The badge artwork with mipmaps, so it stays clean when drawn small.
static func texture(id: int) -> Texture2D:
	if not _textures.has(id):
		var img: Image = (load(Config.ASSET % id) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_textures[id] = ImageTexture.create_from_image(img)
	return _textures[id]

static func badge(id: int, size := 72.0) -> Control:
	var b := TextureRect.new()
	b.texture = texture(id)
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.custom_minimum_size = Vector2(size, size)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_meta("rank", id)
	return b
