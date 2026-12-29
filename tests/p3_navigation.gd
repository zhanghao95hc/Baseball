## Real-time smoke test. Route through the original training main scene.
extends SceneTree
const Duel = preload("res://simulation/duel.gd")
var errors := []

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev,true)
	ev.pressed = false
	root.push_input(ev,true)

func scene(path: String) -> bool:
	for frame in 150:
		await process_frame
		if current_scene and current_scene.scene_file_path==path:
			await process_frame
			return true
	push_error("Timed out loading "+path)
	quit(1)
	return false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://training.tscn")
	if not await scene("res://training.tscn"):
		return
	key(KEY_F3)
	if not await scene("res://live.tscn"):
		return
	var d: Duel = current_scene.duel
	current_scene.testing = true
	key(KEY_ENTER)
	var frames := 0
	var elapsed := Time.get_ticks_usec()
	var time := -1.0
	var visible := 0
	while d.state!=Duel.REVIEW and Time.get_ticks_usec()-elapsed<30000000:
		await process_frame
		frames += 1
		if current_scene.tracking:
			var cam: Camera3D = current_scene.camera
			var pos := cam.unproject_position(d.live.ball)
			if not cam.is_position_behind(d.live.ball) and root.get_visible_rect().has_point(pos):
				visible += 1
			else:
				errors.append(["ball off screen",d.live.now,pos])
		if d.live.acquired and time<0 and d.live.now>=d.live.first_touch+.10:
			time = d.live.now-d.live.first_touch
			key(KEY_A)
			key(KEY_E)
	var seconds := (Time.get_ticks_usec()-elapsed)*.000001
	if d.match_state.score!=[2,2] or time<0 or visible<30:
		errors.append("real time scoring")
	key(KEY_N)
	await process_frame
	if d.row.name!="真帆" or d.state!=Duel.READY:
		errors.append("continued at bat")
	key(KEY_F3)
	if not await scene("res://training.tscn"):
		return
	var summary := {"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name(),
		"seconds":seconds,"frames":frames,"average_fps":frames/seconds,"ball_in_view":visible,
		"tag_up_delay":time,"errors":errors}
	var out := FileAccess.open("res://.p3-captures/navigation.json",FileAccess.WRITE)
	if out:
		out.store_string(JSON.stringify(summary,"  ")+"\n")
	print("P3_NAVIGATION ",JSON.stringify(summary))
	quit(0 if errors.is_empty() else 1)
