## Open a disposable player-test profile and exit via the real confirmation.
extends SceneTree

func _initialize() -> void:
	if "--p7a-trial" not in OS.get_cmdline_user_args():
		quit(1)
		return
	change_scene_to_file("res://game.tscn")
	_exercise.call_deferred()

func _exercise() -> void:
	for i in 8: await process_frame
	var g = current_scene
	var folder: String = g.profile.path.get_base_dir()
	if not folder.begins_with("res://.p7a-captures/trials/") or g.testing or not g.trial_probe.is_physics_processing():
		quit(1)
		return
	for path in [g.save_year.path,g.tour_file.path,g.records.path]:
		if path.get_base_dir()!=folder:
			quit(1)
			return
	g.choose("skip")
	g.choose("quick")
	g.choose("lineup")
	g.choose("play")
	for i in 4: await physics_frame
	g.act("pause")
	for i in 6: await physics_frame
	if g.page!="pause" or g.trial_probe.duration.paused<=0 or g.trial_probe.total!=0 or not FileAccess.file_exists(g.profile.path):
		quit(1)
		return
	g.choose("exit")
	if g.page!="confirm": quit(1); return
	print("P7A_TRIAL isolated, paused, uncompleted game excluded, exit confirmed")
	g.choose("yes")
