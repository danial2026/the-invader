class_name SessionStats
extends RefCounted

enum Outcome {
	NONE,
	VICTORY,
	DEFEAT,
	ABORTED,
}

var active_frames: int = 0
var shots_fired: int = 0
var shots_hit: int = 0
var primary_shots: int = 0
var secondary_shots: int = 0
var bombs_intercepted: int = 0
var damage_received: int = 0
var enemies_eliminated: int = 0
var enemies_surviving: int = 0
var shields_remaining: int = 3


func reset() -> void:
	active_frames = 0
	shots_fired = 0
	shots_hit = 0
	primary_shots = 0
	secondary_shots = 0
	bombs_intercepted = 0
	damage_received = 0
	enemies_eliminated = 0
	enemies_surviving = 0
	shields_remaining = GameConfig.MAX_SHIELDS


func generate_ending_text(
	outcome: int,
	eliminated_bios: Array[Dictionary],
	survivor_bios: Array[Dictionary],
	rng: RandomNumberGenerator = null
) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var duration_sec := float(active_frames) * 0.016
	var accuracy := 0.0
	if shots_fired > 0:
		accuracy = float(shots_hit) * 100.0 / float(shots_fired)

	var lines: Array[String] = []
	match outcome:
		Outcome.VICTORY:
			lines.append("VICTORY... BUT AT WHAT COST?")
			lines.append("")
			lines.append("The skies are clear, and their defense has fallen.")
			lines.append("Somewhere, far away, a family waits for a ship that will never return.")
		Outcome.DEFEAT:
			lines.append("DEFEAT.")
			lines.append("")
			lines.append("Your cannon has fallen. The fighters continue their journey.")
		_:
			lines.append("ENGAGEMENT ABORTED.")
			lines.append("")
			lines.append("You disengaged from the sector before the battle reached its conclusion.")

	lines.append("")
	lines.append("ELIMINATED: %d   SURVIVING: %d   DURATION: %.1fs" % [enemies_eliminated, enemies_surviving, duration_sec])
	lines.append("DAMAGE TAKEN: %d   ACCURACY: %.0f%% (%d/%d)   INTERCEPTED: %d" % [
		damage_received, accuracy, shots_hit, shots_fired, bombs_intercepted
	])

	match outcome:
		Outcome.VICTORY:
			if not eliminated_bios.is_empty():
				var data: Dictionary = eliminated_bios[rng.randi_range(0, eliminated_bios.size() - 1)]
				lines.append("")
				lines.append("%s (%s) never made it home." % [data["name"], data["personality"]])
				var family: Array = data.get("family", [])
				var friends: Array = data.get("friends", [])
				if not family.is_empty():
					var rel: Dictionary = family[0]
					lines.append("%s (%s) will keep looking at the sky." % [rel["name"], rel["relation"]])
					lines.append("\"We are orphans and fatherless, our mothers are as widows.\" - Lamentations 5:3")
				elif not friends.is_empty():
					var fr: Dictionary = friends[0]
					lines.append("%s (%s) still waits for a reply that will never arrive." % [fr["name"], fr["relation"]])
				else:
					lines.append("Their story ends here, in cold silence.")
		Outcome.DEFEAT:
			if not survivor_bios.is_empty():
				var data: Dictionary = survivor_bios[rng.randi_range(0, survivor_bios.size() - 1)]
				lines.append("")
				lines.append("%s (%s) survives." % [data["name"], data["personality"]])
				var family: Array = data.get("family", [])
				if not family.is_empty():
					var rel: Dictionary = family[0]
					lines.append("%s returns to %s (%s), carrying the memory of this battle." % [
						data["name"], rel["name"], rel["relation"]
					])
				else:
					lines.append("The war continues for generations; only survivors return to what remains.")
		_:
			if not eliminated_bios.is_empty():
				lines.append("")
				lines.append("%s fell during the skirmish." % eliminated_bios[0]["name"])
			if not survivor_bios.is_empty():
				lines.append("%s and %d other(s) remain adrift in the dark." % [
					survivor_bios[0]["name"], maxi(0, survivor_bios.size() - 1)
				])

	return "\n".join(lines)
