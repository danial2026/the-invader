class_name BioLoader
extends RefCounted

enum Personality {
	AGGRESSIVE,
	DEFENSIVE,
	CHAOTIC,
	HUNTER,
	STALKER,
	BERSERKER,
	SNIPER,
}


static func personality_name(p: int) -> String:
	match p:
		Personality.AGGRESSIVE:
			return "Aggressive"
		Personality.DEFENSIVE:
			return "Defensive"
		Personality.CHAOTIC:
			return "Chaotic"
		Personality.HUNTER:
			return "Hunter"
		Personality.STALKER:
			return "Stalker"
		Personality.BERSERKER:
			return "Berserker"
		Personality.SNIPER:
			return "Sniper"
		_:
			return "Unknown"


static func map_personality(raw_trait: String) -> int:
	var p := raw_trait.strip_edges().to_lower()
	if _has_any(p, ["aggressive", "combatant", "hostile", "angry", "fighter", "rookie", "sergeant"]):
		return Personality.AGGRESSIVE
	if _has_any(p, ["defensive", "anxious", "cautious", "shy", "scared", "reluctant", "pacifist", "tech support"]):
		return Personality.DEFENSIVE
	if _has_any(p, ["hunter", "tracker", "rival", "speedster", "small"]):
		return Personality.HUNTER
	if _has_any(p, ["stalker", "observer", "creepy", "quiet", "mime", "geologist", "academic", "gardener", "farmer"]):
		return Personality.STALKER
	if _has_any(p, ["berserker", "vanguard", "trucker", "strong", "bear"]):
		return Personality.BERSERKER
	if _has_any(p, ["sniper", "precisionist", "precise", "calm", "accountant", "gazer", "hipster", "nihilist"]):
		return Personality.SNIPER
	if _has_any(p, ["chaotic", "unpredictable", "crazy", "wild", "sleep", "cursed", "glitch"]):
		return Personality.CHAOTIC
	return Personality.CHAOTIC


static func _has_any(text: String, keywords: Array[String]) -> bool:
	for kw in keywords:
		if text.contains(kw):
			return true
	return false


static func default_fallback_bios() -> Array[Dictionary]:
	return [
		{
			"name": "Unit Unknown",
			"personality": "Cautious",
			"bio": "Biographical records unavailable; telemetry recovered from emergency beacon.",
			"stories": ["Signal lost during atmospheric entry."],
			"family": [],
			"friends": [],
		}
	]


static func load_bios(path: String = "res://assets/data/aliens.json") -> Dictionary:
	var target_path := path
	if not FileAccess.file_exists(target_path) and path.begins_with("res://"):
		var disk_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(disk_path):
			target_path = disk_path

	if not FileAccess.file_exists(target_path):
		return {"ok": false, "data": default_fallback_bios(), "error": "missing file: %s" % path}

	var f := FileAccess.open(target_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "data": default_fallback_bios(), "error": "failed to open: %s" % path}

	var text := f.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_ARRAY:
		return {"ok": false, "data": default_fallback_bios(), "error": "invalid JSON array in %s" % path}

	var arr: Array = parsed
	if arr.is_empty():
		return {"ok": false, "data": default_fallback_bios(), "error": "empty biography list in %s" % path}

	var sanitized: Array[Dictionary] = []
	for i in arr.size():
		if typeof(arr[i]) != TYPE_DICTIONARY:
			continue
		var raw: Dictionary = arr[i]
		var entry_name := str(raw.get("name", "")).strip_edges()
		if entry_name.is_empty():
			entry_name = "Unit-%02d" % (i + 1)
		var entry_trait := str(raw.get("personality", "")).strip_edges()
		if entry_trait.is_empty():
			entry_trait = "Unpredictable"

		sanitized.append({
			"name": entry_name,
			"personality": entry_trait,
			"bio": str(raw.get("bio", "")).strip_edges(),
			"stories": _clean_string_array(raw.get("stories", [])),
			"family": _clean_relatives(raw.get("family", [])),
			"friends": _clean_relatives(raw.get("friends", [])),
		})

	if sanitized.is_empty():
		return {"ok": false, "data": default_fallback_bios(), "error": "no valid entries in %s" % path}

	return {"ok": true, "data": sanitized, "error": ""}


static func _clean_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		var s := str(item).strip_edges()
		if not s.is_empty():
			out.append(s)
	return out


static func _clean_relatives(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		out.append({
			"name": str(d.get("name", "")).strip_edges(),
			"relation": str(d.get("relation", "")).strip_edges(),
			"stories": _clean_string_array(d.get("stories", [])),
		})
	return out
