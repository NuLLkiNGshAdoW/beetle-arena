extends SceneTree

const TestResult = preload("res://tests/test_result.gd")
const SaveData = preload("res://scripts/save_data.gd")
const Sfx = preload("res://scripts/sfx.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
	print("FAIL: ", message)


func _run() -> void:
	SaveData.ensure()
	SaveData.sound_on = true
	var sfx := Sfx.new()
	root.add_child(sfx)
	await process_frame

	Sfx.play("boss_death")
	_check(
		sfx._players[0].stream is AudioStreamOggVorbis,
		"boss-death cue did not choose a licensed insect sound"
	)
	_check(sfx._players[0].playing, "boss-death cue did not start playback")
	await create_timer(0.9).timeout

	for player in sfx._players:
		player.stop()
		player.stream = null
	sfx._players.clear()
	sfx.queue_free()
	await process_frame
	Sfx._boss_death_streams.clear()
	Sfx._streams.clear()
	await process_frame
	TestResult.finish(self, _failures, "ALL_AUDIO_TESTS_OK", "AUDIO_TESTS_FAILED")
