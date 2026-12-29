## Real GPU capture and deterministic verification. Enabled only with -- --qa.
extends Node
const F = preload("res://field/dimensions.gd")
const L = preload("res://actors/lineup.gd")
const B = preload("res://simulation/fastball.gd")
const OUT := "res://.p0-captures/"
var errors := PackedStringArray()
var info := {}
var game


func check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		push_error(label)

func _frame(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(OUT+file+".jpg",.96) == OK, file+" capture")

func _calibrate() -> void:
	var cast: L = game.lineup
	var path := cast.flight
	info.engine = Engine.get_version_info().string
	var markers: Dictionary = game.park.anchors
	var a := Vector3.ZERO
	for point in ["一垒","二垒","三垒","本垒"]:
		var b: Vector3 = markers[point].global_position
		check(absf(a.distance_to(b)-27.432)<.00001,"base "+point)
		a=b
	check(markers["投手板"].global_position.distance_to(Vector3(0,.254,-18.4404))<.00001,"rubber")
	check(absf(F.edge(-PI/4).length()-98.0)<.00002 and absf(F.edge(PI/4).length()-98.0)<.00002 and F.edge(0).length()==120,"outfield")
	check(Engine.physics_ticks_per_second==120,"physics FPS")
	check(path.actual_break.distance_to(Vector3(-.04,.32,0))<.03,"four-seam break")
	check(absf(path.launch.length()*3.6-140)<.001,"release speed")
	var plate := path.position_at(path.plate_time)
	check(plate.distance_to(F.TARGET)<.0001,"plate target")
	check(path.contact_time<path.plate_time and path.plate_time<path.glove_time,"plane order")
	check(absf(path.position_at(path.contact_time).z+.55)<.00001,"contact plane")
	var chain := [F.FRONT, F.CONTACT, path.contact_time, path.plate_time, path.glove_time]
	print("Planes ",chain)
	game.seek(L.RELEASE_TICK)
	var separation := cast.ball.global_position.distance_to(cast.pitcher.hand_socket.global_position)
	check(separation<.05,"hand socket")
	info["release_m"] = Array([cast.release_point.x,cast.release_point.y,cast.release_point.z])
	info["hand_error_m"] = separation
	info["speed_kmh"] = path.launch.length()*3.6
	info["plate_m"] = [plate.x,plate.y,plate.z]
	info["times_ms"] = {"contact":path.contact_time*1000,"plate":path.plate_time*1000,"pocket":path.glove_time*1000}
	info["break_cm"] = [path.actual_break.x*100,path.actual_break.y*100]
	var caught := L.RELEASE_TICK+path.glove_time*B.HZ
	game.seek(caught)
	var miss := cast.catcher.pocket.global_position.distance_to(cast.mitt_point)
	check(miss<.0001,"glove target")
	info["pocket_error_m"] = miss
	game.seek((L.RELEASE+path.plate_time)*B.HZ)
	check(cast.phase=="过板","plate phase")
	game.seek(caught)
	check(cast.phase=="接牢","glove phase")
	var grip_error := 0.0
	var reach := Vector2.ZERO
	var right_foot_error := 0.0
	var left_foot_error := 0.0
	for i in L.END_TICK+1:
		game.seek(i)
		for j in 2:
			var hand: Vector3 = cast.hitter.arms[j][7].global_position
			var arm_length: float = cast.pitcher.arms[j][0].scale.y
			var leg_length: float = cast.pitcher.legs[j][1].scale.y
			reach.x = maxf(reach.x,arm_length)
			reach.y = maxf(reach.y,leg_length)
			var shoe: Vector3 = cast.pitcher.legs[j][0].global_position
			if j==0 and i<=103:
				right_foot_error = maxf(right_foot_error,absf(shoe.y-F.elevation(shoe)))
			if j==1 and i>=125:
				left_foot_error = maxf(left_foot_error,absf(shoe.y-F.elevation(shoe)))
			grip_error = maxf(grip_error,hand.distance_to(cast.grip_points[j]))
		if i<L.RELEASE_TICK:
			check(cast.ball.position.distance_to(cast.pitcher.hand_socket.global_position)<.00001,"holding ball")
		elif i>=caught:
			check(cast.ball.position.distance_to(cast.catcher.pocket.global_position)<.00001,"receiving ball")
	check(grip_error<.01,"both hands on bat")
	info["grip_error_m"] = grip_error
	info["plant_error_m"] = [right_foot_error,left_foot_error]
	info["pitcher_max_segment_m"] = [reach.x,reach.y]
	check(reach.x<.341 and reach.y<.44,"pitcher segment lengths")
	check(maxf(right_foot_error,left_foot_error)<.001,"pivot and lead foot anchors")
	var camera: Camera3D = game.camera
	var size: Vector2 = game.ui.size
	for view in 2:
		game.set_view(view)
		var h := camera.unproject_position(Vector3(0,camera.position.y,-10000)).y/size.y if view==0 else 0.0
		var zone := camera.unproject_position(F.TARGET)/size
		info["view_%d"%view] = {"zone_center":[zone.x,zone.y],"vertical_fov":camera.fov,"camera_m":[camera.position.x,camera.position.y,camera.position.z]}
		if view==0:
			info.horizon = h
			check(h>=.36 and h<=.40 and zone.y>=.56 and zone.y<=.61,"batter camera framing")
		for point in F.zone():
			check(camera.is_position_in_frustum(point),"corners in view")
		for i in range(0,ceili(path.glove_time*B.HZ)+1):
			game.seek(L.RELEASE_TICK+i)
			var pos: Vector3 = cast.ball.global_position
			var uv: Vector2 = camera.unproject_position(pos)/size
			check(uv.x>=.05 and uv.x<=.95 and uv.y>=.10 and uv.y<=.80,"ball in view %d/%d"%[view,i])
			game.set_view(1-view)
			check(pos.is_equal_approx(cast.ball.global_position),"view changes playhead")
			game.set_view(view)
	game.seek(0)

func run(root) -> void:
	game=root
	if DisplayServer.get_name()=="headless":
		_calibrate()
		print("P0 geometry ", "OK" if errors.is_empty() else errors)
		get_tree().quit(0 if errors.is_empty() else 1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for j in 12:
		await RenderingServer.frame_post_draw
	info["render"] = [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_driver_name(),RenderingServer.get_current_rendering_method(),str(get_viewport().get_texture().get_image().get_size())]
	_calibrate()
	print("P0: ",JSON.stringify(info))
	if "--video-frames" in OS.get_cmdline_user_args():
		await _video()
		get_tree().quit(0 if errors.is_empty() else 1)
		return
	await _controls()
	await _performance()
	for view in 4:
		game.set_view(view)
		game.seek(0)
		game.measuring = false
		await _frame("view%d"%view)
		game.measuring = true
		game.seek(157)
		await _frame("marks%d"%view)
		game.measuring = false
		if view!=2:
			for tick in [73,106,125,137,144,149,156,165,180,193,198,203,220,267]:
				game.seek(tick)
				await _frame("v%d_%03d"%[view,tick])
		if view==3:
			game.seek((L.RELEASE+game.lineup.flight.glove_time)*B.HZ)
			await _frame("glove")
			game.seek((L.RELEASE+game.lineup.flight.plate_time)*B.HZ)
			game.measuring = true
			await _frame("crossing")
	info["errors"] = Array(errors)
	var file := FileAccess.open(OUT+"report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(info,"  "))
	file.close()
	print("P0 CHECKS ", "OK" if errors.is_empty() else errors)
	get_tree().quit(0 if errors.is_empty() else 1)

func _key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		get_viewport().push_input(event,true)

func _controls() -> void:
	_key(KEY_1)
	_key(KEY_M)
	check(game.measuring,"hotkey M")
	_key(KEY_M)
	_key(KEY_L)
	_key(KEY_SPACE)
	check(game.running and game.slow,"start slow")
	for i in 12:
		await get_tree().physics_frame
	check(game.tick>=2 and game.tick<=4,"slow playback")
	_key(KEY_P)
	check(not game.running,"pause")
	var still: float = game.tick
	_key(KEY_2)
	check(game.view==1 and game.tick==still,"switch in place")
	_key(KEY_RIGHT)
	var advanced: float = game.tick
	check(advanced > still and advanced-still<=1.001,"step forward")
	_key(KEY_LEFT)
	check(absf(game.tick-advanced+1.0)<.001,"step back")
	_key(KEY_TAB)
	check(game.view==2,"cycle camera")
	var rect: Rect2 = game.ui.hits.cam4
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = rect.get_center()
	mouse.pressed = true
	get_viewport().push_input(mouse,true)
	check(game.view==3,"mouse tab")
	mouse.pressed = false
	get_viewport().push_input(mouse,true)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_RIGHT_SHOULDER
	button.pressed = true
	get_viewport().push_input(button,true)
	check(game.view==0,"controller tab")
	_key(KEY_H)
	check(not game.ui.visible,"hide controls")
	_key(KEY_H)
	_key(KEY_L)
	_key(KEY_R)
	check(not game.slow and game.tick==0.0,"reset")
	_key(KEY_F8)
	check(game.recorder!=null,"logging")
	if game.recorder:
		var log_path: String = game.recorder.get_path()
		_key(KEY_SPACE)
		for i in 8:
			await get_tree().process_frame
		_key(KEY_F8)
		var csv := FileAccess.get_file_as_string(log_path)
		check(csv.contains(",pitch,") and csv.count("\n")>=6,"frame and input log")
		info["log_rows"] = csv.count("\n")-1
	_key(KEY_R)
	info["controls"] = "key, mouse, gamepad events injected via viewport"

func _performance() -> void:
	var results := []
	for camera in [0,1]:
		game.set_view(camera)
		for i in 30:
			await RenderingServer.frame_post_draw
		var frame_ms := PackedFloat32Array()
		var previous := Time.get_ticks_usec()
		_key(KEY_SPACE)
		while game.running and frame_ms.size()<1500:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			frame_ms.append((now-previous)/1000.0)
			previous = now
		check(game.tick==L.END_TICK and not game.running,"full throw")
		check(game.lineup.phase=="接牢","catch result")
		var duration := 0.0
		for elapsed in frame_ms:
			duration+=elapsed
		frame_ms.sort()
		results.append({"view":camera+1,"frames":frame_ms.size(),"total_ms":duration,"mean_fps":frame_ms.size()*1000.0/duration,
			"p95_ms":frame_ms[ceili(.95*frame_ms.size())-1],"p99_ms":frame_ms[ceili(.99*frame_ms.size())-1]})
		_key(KEY_R)
	info["throws"] = results
	print("P0 runtime ",results)

func _video() -> void:
	# Only the engine renders frames. Playback timestamps are sampled at 60 fps.
	game.ui.preview_recording = true
	var folder := OUT+"clip/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var frame := 0
	for setup in [[2,120],[0,180],[1,180],[3,192],[1,180]]:
		game.set_view(setup[0])
		for i in setup[1]:
			game.measuring = frame>=672
			game.slow = frame>=480
			if setup[0]==2:
				game.cam_angle = lerpf(-.11,.11,i/120.0)
				game.set_view(2)
				game.seek(0)
			elif setup[0]==3 or game.measuring:
				game.seek(135.0+i*.5)
			else:
				game.seek(maxi(0,i-6)*2)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img.save_jpg(folder+"%05d.jpg"%frame,.97)!=OK:
				check(false,"frame write")
				return
			frame+=1
	print("P0 video frames ",frame)
