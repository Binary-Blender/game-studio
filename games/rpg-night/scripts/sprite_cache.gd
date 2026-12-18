extends RefCounted
## Caches modern HD-2D sprite textures for heroes, allies, enemies, bosses, and dungeon props.
## Gracefully returns null for any missing key so future GM modules fall back to clean medallions.

static var _cache: Dictionary = {}

const ENEMY_KEYS := {
	"Kobold Slinger": "bramble_kobold",
	"Bone Rattler": "bramble_skeleton",
	"Rust Beetle": "bramble_beetle",
	"Clockwork Golem": "bramble_golem",
	"Malakor the Brass Lich": "bramble_boss",
	"Sec-Drone": "chrome_drone",
	"Corp Guard": "chrome_guard",
	"Cyber Hound": "chrome_hound",
	"Enforcer Exo": "chrome_exo",
	"AEGIS-9 Combat Mech": "chrome_boss",
	"Mire Cultist": "saltmarsh_cultist",
	"Deep Spawn": "saltmarsh_deepspawn",
	"Barnacle Husk": "saltmarsh_husk",
	"Star-Touched": "saltmarsh_startouched",
	"The Tide-Weaver": "saltmarsh_boss",
}

const ALLY_KEYS := {
	"bramble_and_bone:marge": "bramble_hilda",
	"bramble_and_bone:toby": "bramble_zog",
	"chrome_corridor:lou": "chrome_vex",
	"chrome_corridor:nadia": "chrome_sable",
	"shadows_saltmarsh:dale": "saltmarsh_whitmore",
	"shadows_saltmarsh:marge": "saltmarsh_okafor",
}

const MOD_PREFIX := {
	"bramble_and_bone": "bramble",
	"chrome_corridor": "chrome",
	"shadows_saltmarsh": "saltmarsh",
}


static func get_tex(key: String) -> Texture2D:
	if key == "":
		return null
	if _cache.has(key):
		return _cache[key] as Texture2D
	var path := "res://assets/sprites/%s.png" % key
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_p := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_p):
			var img := Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func hero_tex(module_id: String, class_id: String) -> Texture2D:
	var pref := str(MOD_PREFIX.get(module_id, ""))
	return get_tex("%s_%s" % [pref, class_id])


static func ally_tex(module_id: String, npc_id: String) -> Texture2D:
	return get_tex(str(ALLY_KEYS.get("%s:%s" % [module_id, npc_id], "")))


static func enemy_tex(enemy_name: String) -> Texture2D:
	return get_tex(str(ENEMY_KEYS.get(enemy_name, "")))


static func prop_tex(module_id: String, kind: String) -> Texture2D:
	var pref := str(MOD_PREFIX.get(module_id, ""))
	return get_tex("%s_%s" % [pref, kind])
