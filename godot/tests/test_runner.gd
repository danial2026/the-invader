extends SceneTree

const BioTests := preload("res://tests/test_bio_loader.gd")
const AITests := preload("res://tests/test_ai_system.gd")
const CombatTests := preload("res://tests/test_combat_and_narratives.gd")
const SceneTests := preload("res://tests/test_scene_flow.gd")
const DifficultyTests := preload("res://tests/test_difficulty_and_pacing.gd")
const MemoryTests := preload("res://tests/test_memory_and_lifecycle.gd")

var failures: Array[String] = []
var assertions_passed: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Running The Invader Godot Headless Test Suite ===")
	BioTests.run_all(self)
	print("[PASS] test_bio_loader")
	AITests.run_all(self)
	print("[PASS] test_ai_system")
	await CombatTests.run_all(self)
	print("[PASS] test_combat_and_narratives")
	await SceneTests.run_all(self)
	print("[PASS] test_scene_flow")
	await DifficultyTests.run_all(self)
	print("[PASS] test_difficulty_and_pacing")
	await MemoryTests.run_all(self)
	print("[PASS] test_memory_and_lifecycle")

	if failures.is_empty():
		print("ALL GODOT TESTS PASSED (%d assertions)" % assertions_passed)
		quit(0)
	else:
		for f in failures:
			push_error("TEST FAILURE: " + f)
		printerr("GODOT TESTS FAILED (%d failures)" % failures.size())
		quit(1)


func assert_true(cond: bool, msg: String) -> void:
	if cond:
		assertions_passed += 1
	else:
		failures.append(msg)
		printerr("FAIL: ", msg)


func assert_false(cond: bool, msg: String) -> void:
	assert_true(not cond, msg)


func assert_eq(got: Variant, want: Variant, msg: String) -> void:
	if got == want:
		assertions_passed += 1
	else:
		var detail := "%s (got=%s, want=%s)" % [msg, str(got), str(want)]
		failures.append(detail)
		printerr("FAIL: ", detail)
