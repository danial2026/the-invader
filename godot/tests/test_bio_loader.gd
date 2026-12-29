extends RefCounted


static func run_all(t) -> void:
	_test_valid_aliens_and_all_profiles(t)
	_test_missing_and_malformed_fallbacks(t)
	_test_sprite_rects_fit_sheet(t)


static func _test_valid_aliens_and_all_profiles(t) -> void:
	var res := BioLoader.load_bios("res://assets/data/aliens.json")
	t.assert_true(bool(res["ok"]), "expected aliens.json to load cleanly: %s" % res["error"])
	var aliens: Array = res["data"]
	t.assert_eq(aliens.size(), 22, "expected 22 aliens in aliens.json")

	var counts := {}
	for a in aliens:
		t.assert_true(not str(a["name"]).is_empty(), "alien name must not be empty")
		t.assert_true(not str(a["bio"]).is_empty(), "alien bio must not be empty")
		var p := BioLoader.map_personality(str(a["personality"]))
		counts[p] = int(counts.get(p, 0)) + 1

	for p in [
		BioLoader.Personality.AGGRESSIVE,
		BioLoader.Personality.DEFENSIVE,
		BioLoader.Personality.CHAOTIC,
		BioLoader.Personality.HUNTER,
		BioLoader.Personality.STALKER,
		BioLoader.Personality.BERSERKER,
		BioLoader.Personality.SNIPER,
	]:
		t.assert_true(int(counts.get(p, 0)) > 0, "expected profile %s mapped from aliens.json" % BioLoader.personality_name(p))


static func _test_missing_and_malformed_fallbacks(t) -> void:
	var missing := BioLoader.load_bios("res://assets/data/does_not_exist.json")
	t.assert_false(bool(missing["ok"]), "missing bios file should report ok=false")
	t.assert_true((missing["data"] as Array).size() >= 1, "missing bios file should provide fallback entry")

	var bad_path := "/tmp/invader_bad_bios.json"
	var f := FileAccess.open(bad_path, FileAccess.WRITE)
	f.store_string("{invalid json")
	f.close()
	var bad := BioLoader.load_bios(bad_path)
	t.assert_false(bool(bad["ok"]), "malformed bios JSON should report ok=false")

	var empty_path := "/tmp/invader_empty_bios.json"
	var f2 := FileAccess.open(empty_path, FileAccess.WRITE)
	f2.store_string("[]")
	f2.close()
	var empty := BioLoader.load_bios(empty_path)
	t.assert_false(bool(empty["ok"]), "empty bios array should report ok=false")
	DirAccess.remove_absolute(bad_path)
	DirAccess.remove_absolute(empty_path)


static func _test_sprite_rects_fit_sheet(t) -> void:
	var tex := GameConfig.load_sprite_sheet()
	t.assert_true(tex != null, "sprite sheet must load")
	var sheet_rect := Rect2(Vector2.ZERO, tex.get_size())
	for r in [
		GameConfig.CANNON_SPRITE,
		GameConfig.CANNON_EXPLODE,
		GameConfig.ALIEN_EXPLODE,
		GameConfig.BEAM_SPRITE,
		GameConfig.BOMB_SPRITE,
	]:
		t.assert_true(sheet_rect.encloses(r), "sprite rect %s must fit inside %s" % [str(r), str(sheet_rect)])
	for r in GameConfig.ALIEN_SPRITES + GameConfig.ALIEN_ALT_SPRITES:
		t.assert_true(sheet_rect.encloses(r), "alien rect %s must fit inside %s" % [str(r), str(sheet_rect)])
