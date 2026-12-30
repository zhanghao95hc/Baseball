## A3, C6, G1, H2. Drive the normal viewport. The P4 contest sends the
## same inputs as before, and the QA suite redirects all save paths.
extends "res://tests/p6a_runtime.gd"
const OUT := "res://.p7a-captures/"
var proof := {}
var clock_ms := 0

# QA advances the engine manually. Supply a synthetic clock explicitly so
# this log can never be mistaken for a person's real-time measurements.
func tick(n := 1) -> void:
	super(n)
	clock_ms += roundi(1000.*DT*n)
	g.trial_probe.sample(clock_ms)

func snap(label: String) -> void:
	g.trial_probe.sample(clock_ms)
	if captured.has(label): return
	if label.begins_with("bat") or label.begins_with("target") or label in ["pause","wind","inplay","call","change","finish","finish_win"]: return
	paint()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(OUT+label+".jpg",.94)==OK,label)
	if g.page in ["box","bat_review","practice_result"]:
		for id in g.items():
			check(id in g.ui.hits and Rect2(96,54,1728,972).encloses(g.ui.hits[id]),"missing or unsafe "+id)
	captured[label] = true
	print("P7A_FRAME ",label," ",g.page)

func _revisit(label: String) -> void:
	var m = g.bat_review
	var prev: Dictionary = m.current()
	var number: int = prev.entry.pitch
	var sample: Dictionary = g.match_game.recorded[number-1]
	var path: PackedVector3Array = sample.pitch.samples.duplicate()
	var selected: Array = m.selection.duplicate()
	navigate("watch")
	check(g.page=="replay" and g.tape==sample.tape,"selected replay")
	tick(60)
	await snap(label+"_replay")
	key(KEY_ESCAPE,JOY_BUTTON_B)
	check(g.page=="bat_review" and g.items()[g.cursor]=="watch" and m.current()==prev,"back to replay source")
	navigate("rehearse")
	check(g.page=="" and g.quick!=g.match_game and g.quick.pitch==sample.pitch and g.quick.pitch.samples==path,"same delivery")
	check(g.quick.match_state.batter()==prev.entry.batter and g.quick.match_state.fielder("P")==prev.entry.pitcher,"same participants")
	await snap(label+"_practice")
	confirm()
	if label=="mine":
		while g.quick.t<g.quick.pitch.contact_time-.145: tick()
		paint()
		aim(g.quick.pitch.contact-Vector3.UP*.018,true)
	wait_verdict()
	check(g.quick.swing.hit if label=="mine" else g.quick.swing.mode==0,"comparison response "+label)
	await snap(label+"_result")
	check(g.page=="practice_result" and g.items()==["repeat","end_drill"],"only retry and back")
	navigate("repeat")
	check(g.quick.pitch.samples==path,"repeat path")
	key(KEY_ESCAPE,JOY_BUTTON_START)
	navigate("end_drill")
	check(g.page=="bat_review" and g.quick==g.match_game and m.current()==prev and selected==m.selection and g.items()[g.cursor]=="rehearse","practice return focus and row")
	proof[label] = [number,prev.entry.batter,prev.entry.kind,prev.entry.call]

func _exercise() -> void:
	navigate("skip")
	g.opt.side = 0
	g.opt.school = 1
	navigate("quick")
	navigate("lineup")
	confirm()
	check(g.quick.batting and g.plate_card.is_empty(),"first batter starts clean")
	for i in 2:
		confirm()
		wait_verdict()
		confirm()
		check(g.plate_card.size()==i+1,"append settled pitch")
	await snap("card")
	key(g.profile.code("book",false))
	await snap("book")
	check(g.page=="history","in-game book")
	key(g.profile.code("book",false))
	check(g.page=="","back to game")
	await contest(false)
	if g.page!="box": return
	var q = g.match_game
	var sample: Dictionary = g.trial_probe.latest
	check(sample.get("source")=="automation" and sample.get("pitches")==q.match_state.version,"automatic data marked and counted")
	check(sample.get("first_decision_ms",-1)>0 and sample.get("active_ms",0)<sample.get("elapsed_ms",0),"decision time and paused time")
	check(FileAccess.file_exists(OUT+"quick-01.json"),"temporary output")
	var before: Dictionary = q.match_state.snapshot()
	var history: Array = q.ump.book.history()
	var streams := [q.rng.state,q.sensor.state,q.chooser.state]
	var turn: Dictionary = g.final_page.turn.duplicate(true)
	await snap("results")
	click("analyze")
	if g.page!="bat_review": check(false,"open explorer"); return
	var m = g.bat_review
	check(m.side==q.player_side and m.rows[0].size()+m.rows[1].size()==history.size(),"all and only recorded pitches")
	await snap("review")
	var index: int = m.selection[m.side]
	key(KEY_RIGHT)
	check(m.selection[m.side]==(index+1)%m.rows[m.side].size(),"keyboard next")
	key(KEY_LEFT)
	check(m.selection[m.side]==index,"keyboard previous")
	var active: int = m.current().first
	navigate("prev_pa")
	check(m.current().first!=active,"previous PA")
	navigate("next_pa")
	check(m.selection[m.side]==active,"next PA opens on first pitch")
	# The opening two takes were deliberate. The opposing lineup may swing
	# at every pitch, so never assume a take from that side.
	joy = true
	for i in m.rows[m.side].size():
		if m.selection[m.side]==0: break
		key(KEY_LEFT,JOY_BUTTON_DPAD_LEFT)
	check(m.current().entry.action=="take" and m.current().entry.pitch==1,"gamepad selects opening take")
	g.opt.size = 2
	await snap("take")
	joy = false
	click("pitch_row_1")
	check(m.selection[m.side]==1,"click pitch")
	for i in m.rows[m.side].size():
		if m.current().entry.hit and m.current().entry.outs.size(): break
		key(KEY_RIGHT)
	check(m.current().entry.hit and m.current().entry.outs.size()>0,"hit with an out")
	await snap("running")
	await _revisit("mine")
	var own: int = m.current().entry.pitch
	joy = true
	navigate("other_side")
	check(m.side==1-q.player_side,"opposing lineup")
	await snap("opponent")
	key(KEY_LEFT,JOY_BUTTON_DPAD_LEFT)
	check(m.current().entry.pitch!=turn.pitch,"pick a non-turning-point pitch")
	await snap("away")
	await _revisit("theirs")
	navigate("other_side")
	check(m.current().entry.pitch==own,"per-side cursor")
	check(q.match_state.snapshot()==before and q.ump.book.history()==history and g.final_page.turn==turn,"state, scorebook, turn preserved")
	check(streams==[q.rng.state,q.sensor.state,q.chooser.state],"game random streams preserved")
	key(KEY_ESCAPE,JOY_BUTTON_B)
	check(g.page=="box" and g.items()[g.cursor]=="analyze","return to results")
	check(g.trial_probe.total==1 and g.trial_probe.latest==sample,"no second log during replay or practice")
	await snap("large")
	navigate("again")
	check(g.bat_review==null and g.plate_card.is_empty() and g.quick.recorded.is_empty(),"clean restart")

func run(root,_soak: bool) -> void:
	g = root
	g.replay_seed = 6524
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	await _exercise()
	for channel in [g.ambient.wind,g.ambient.cheer,g.ambient.voice]: channel.stop()
	await get_tree().create_timer(.45).timeout
	var result := JSON.stringify({"checks":checks,"errors":errors,"frames":captured.size(),"games":stats,"proof":proof,
		"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()})
	var file := FileAccess.open(OUT+"runtime.json",FileAccess.WRITE)
	file.store_line(result)
	file.close()
	print("P7A_RUNTIME ",result)
	get_tree().quit(0 if errors.is_empty() else 1)
