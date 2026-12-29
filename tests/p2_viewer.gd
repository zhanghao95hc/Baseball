extends Node
const DIR := "res://.p2-captures/"
var errors := []
var checks := 0
var panel
var report := {}

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		errors.append(what)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event,true)
	event.pressed = false
	get_viewport().push_input(event,true)

func click(name_of_control: String) -> void:
	var e := InputEventMouseButton.new()
	e.position = panel.hits[name_of_control].get_center()+panel.offset
	e.pressed = true
	e.button_index = MOUSE_BUTTON_LEFT
	get_viewport().push_input(e,true)
	e.pressed = false
	get_viewport().push_input(e,true)

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	report.resolution = [image.get_width(),image.get_height()]
	check(image.save_jpg(DIR+label+".jpg",.95)==OK,label)

func run(root) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	await get_tree().process_frame
	await get_tree().process_frame
	var practice := root is Node3D
	if practice:
		key(KEY_2)
		key(KEY_V)
		await shot("entry")
		key(KEY_F2)
		await get_tree().process_frame
		panel = root.get_node("RulesReview")
		check(root.frozen,"training frozen")
	else:
		panel = root
	report.engine = Engine.get_version_info().string
	report.gpu = RenderingServer.get_video_adapter_name()
	await shot("double_play")
	check(panel.viewer.no==6 and panel.state.score==[0,0],"R06")
	key(KEY_LEFT)
	key(KEY_LEFT)
	await shot("pending")
	check(panel.frame.ruling.pending.size()==1 and panel.state.score==[0,0],"pending score only")
	click("case_7")
	await shot("advance")
	check(panel.state.score==[1,0],"R07 credit")
	click("variant_2")
	check(panel.state.score==[0,0],"R07 tie")
	key(KEY_HOME)
	key(KEY_SPACE)
	check(panel.playing and panel.index==0,"play")
	panel._process(.95)
	key(KEY_SPACE)
	check(not panel.playing and panel.index==1,"pause")
	key(KEY_END)
	var count := 0
	for i in range(1,16):
		panel.select(i)
		for j in maxi(1,panel.viewer.options.size()):
			if j!=0:
				key(KEY_TAB)
			await RenderingServer.frame_post_draw
			check(panel.viewer.final.status=="committed" and panel.viewer.variant==j,"complete branch")
			check(panel.hits.has("event_0") and panel.hits.has("case_15"),"click targets")
			count += 1
			if i in [1,2,9,10,11,12,13,15]:
				await shot("R%02d-%d"%[i,j])
	report.branches = count
	check(count==22,"all inputs")
	if practice:
		key(KEY_ESCAPE)
		await get_tree().process_frame
		check(not root.frozen and root.session.kind==1 and root.session.pace==1,"unchanged practice")
		key(KEY_ENTER)
		check(root.session.state==root.Drill.PLAY,"resume pitch")
	report.checks = checks
	report.failures = errors
	var file := FileAccess.open(DIR+"viewer.json",FileAccess.WRITE)
	file.store_line(JSON.stringify(report,"  "))
	print("P2 VIEWER ",JSON.stringify(report))
	get_tree().quit(int(not errors.is_empty()))
