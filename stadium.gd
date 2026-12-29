extends Node3D

const Field = preload("res://field/dimensions.gd")
const Players = preload("res://actors/lineup.gd")
const BallPath = preload("res://simulation/fastball.gd")
const Capture = preload("res://tests/capture.gd")
@onready var park = $Ballpark
@onready var lineup: Players = $Lineup
@onready var camera: Camera3D = $Camera
@onready var ui = $Instruments
var view := 0
var measuring := false
var running := false
var slow := false
var tick := 0.0
var frame_ms := 0.0
var input_us := 0
var last_frame_us := 0
var cam_angle := 0.0
var zoom := 1.0
var last_input := ""
var recorder: FileAccess
var sim_id := 0

func _ready() -> void:
	ui.game = self
	set_view(0)
	if "--qa" in OS.get_cmdline_user_args():
		var probe := Capture.new()
		add_child(probe)
		probe.call_deferred("run", self)

func set_view(index: int) -> void:
	view = posmod(index,4)
	camera.cull_mask = 1 if view == 0 else 3
	match view:
		0:
			camera.position = Vector3(.22,1.50,4.08)
			camera.rotation = Vector3(deg_to_rad(-5.04),.031,0)
			camera.fov = 38
		1:
			camera.position = Vector3(-1.65,2.1,Field.RUBBER.z-5.45)
			camera.look_at(Vector3(-.21,-.37,0))
			camera.fov = 30
		2:
			var center := Vector3(0,0,-38)
			camera.position = center+Vector3(0,121,105).rotated(Vector3.UP,cam_angle)*zoom
			camera.look_at(center)
			camera.fov = 45
		3:
			camera.position = Vector3(4.55,1.43,1.25)
			camera.look_at(Vector3(-.29,.925,.12))
			camera.fov = 33
	ui.queue_redraw()

func _physics_process(_delta: float) -> void:
	if running:
		tick = minf(tick+(.25 if slow else 1.0),Players.END_TICK)
		if tick >= Players.END_TICK:
			running = false

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if last_frame_us != 0:
		var elapsed := (now-last_frame_us) / 1000.0
		frame_ms = lerpf(frame_ms,elapsed,.09) if frame_ms>0 else elapsed
		if recorder:
			recorder.store_csv_line(PackedStringArray([str(now),str(sim_id),str(view+1),str(input_us),last_input,str(tick),str(elapsed)]))
			last_input = ""
	last_frame_us = now
	if running:
		var advance := Engine.get_physics_interpolation_fraction() * (.25 if slow else 1.0)
		lineup.pose_at(minf(tick+advance, Players.END_TICK)*BallPath.DT)
	elif not is_equal_approx(lineup.time,tick*BallPath.DT):
		lineup.pose_at(tick*BallPath.DT)
	ui.queue_redraw()

func seek(to_tick: float) -> void:
	running = false
	tick = clampf(to_tick,0,Players.END_TICK)
	lineup.pose_at(tick*BallPath.DT)
	ui.queue_redraw()

func perform(action: String) -> void:
	input_us = Time.get_ticks_usec()
	last_input = action
	match action:
		"cam1","cam2","cam3","cam4": set_view(action.right(1).to_int()-1)
		"next": set_view(view+1)
		"pitch":
			sim_id += 1
			seek(0)
			running = true
		"pause":
			if running:
				seek(lineup.time*BallPath.HZ)
			elif tick >= Players.END_TICK:
				perform("pitch")
			else:
				running = true
		"ruler": measuring = not measuring
		"slow": slow = not slow
		"back": seek(ceilf(lineup.time*BallPath.HZ-.00001)-1)
		"forward": seek(floorf(lineup.time*BallPath.HZ+.00001)+1)
		"reset":
			seek(0)
			cam_angle = 0
			zoom = 1
			set_view(view)
		"hud": ui.visible = not ui.visible
		"log":
			if recorder:
				recorder.close()
				recorder = null
			else:
				recorder = FileAccess.open("user://p0-%d-%d.csv" % [int(Time.get_unix_time_from_system()),input_us],FileAccess.WRITE)
				if recorder:
					recorder.store_line("time_us,throw,view,input_us,action,simulation_tick,frame_ms")
					print("P0 telemetry: ",ProjectSettings.globalize_path(recorder.get_path()))
		"quit": get_tree().quit()
	ui.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var command := ""
	if event is InputEventKey and event.pressed and not event.echo:
		command = {KEY_1:"cam1",KEY_2:"cam2",KEY_3:"cam3",KEY_4:"cam4",KEY_TAB:"next",
			KEY_SPACE:"pitch",KEY_ENTER:"pitch",KEY_P:"pause",KEY_M:"ruler",KEY_R:"reset",
			KEY_LEFT:"back",KEY_RIGHT:"forward",KEY_L:"slow",KEY_H:"hud",KEY_F8:"log",
			KEY_ESCAPE:"quit"}.get(event.keycode,"")
	elif event is InputEventJoypadButton and event.pressed:
		command = {JOY_BUTTON_A:"pitch",JOY_BUTTON_RIGHT_SHOULDER:"next",JOY_BUTTON_X:"ruler",
			JOY_BUTTON_Y:"slow",JOY_BUTTON_START:"pause",JOY_BUTTON_DPAD_LEFT:"back",
			JOY_BUTTON_DPAD_RIGHT:"forward",JOY_BUTTON_B:"reset"}.get(event.button_index,"")
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			command = ui.action_at(event.position) if ui.visible else ""
			if command == "" and view != 2:
				command = "pitch"
		elif view==2 and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom*(.89 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.12),.35,1.45)
			set_view(view)
	elif view==2 and event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		cam_angle -= event.relative.x*.005
		set_view(2)
	if command!="":
		perform(command)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and running and not "--qa" in OS.get_cmdline_user_args():
		perform("pause")
	if what==NOTIFICATION_EXIT_TREE and recorder:
		recorder.close()
