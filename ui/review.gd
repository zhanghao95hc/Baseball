## A stand-alone H3 viewer, also opened by F2 from practice at rest.
extends "res://ui/instruments.gd"
const Review = preload("res://ui/review_data.gd")
const X = preload("res://rules/examples.gd")
const NAVY := Color("0a2b37")
const DEEP := Color("0b4149")
const TEAL := Color("00766c")
const MINT := Color("d9efe5")
const WHITE := Color("fffef8")
const GREY := Color("567178")
const RULE := Color("d6dfd9")
const AMBER := Color("ffcd68")
const RED := Color("dc5940")
const HOME := Vector2(878,740)
const BASES := [HOME,HOME+Vector2(155,-155),HOME+Vector2(0,-310),HOME+Vector2(-155,-155),HOME]
var viewer := Review.new()
var index := 0
var playing := false
var elapsed := 0.0
var offset := Vector2.ZERO
var host
var hover := ""
var frame: Dictionary
var state: Dictionary

func _ready() -> void:
	z_index = 20
	select(6)
	if not host and "--p2-qa" in OS.get_cmdline_user_args():
		var probe: Node = load("res://tests/p2_viewer.gd").new()
		add_child(probe)
		probe.call_deferred("run",self)

func select(n: int, variant := 0) -> void:
	viewer.load_case(posmod(n-1,15)+1,variant)
	seek(viewer.frames.size()-1)

func seek(i: int) -> void:
	index = clampi(i,0,viewer.frames.size()-1)
	playing = false
	elapsed = 0
	frame = viewer.frames[index]
	state = frame.state
	queue_redraw()

func _process(dt: float) -> void:
	if playing:
		elapsed += dt
		if elapsed>=.88:
			seek(index+1)
			playing = index<viewer.frames.size()-1

func act(command: String) -> void:
	match command:
		"close":
			if host:
				host.frozen = false
				host.ui.queue_redraw()
				queue_free()
			else:
				get_tree().quit()
		"up": select(viewer.no-1)
		"down": select(viewer.no+1)
		"switch": select(viewer.no,viewer.variant+1)
		"first": seek(0)
		"back": seek(index-1)
		"forward": seek(index+1)
		"end": seek(viewer.frames.size()-1)
		"play":
			if index==viewer.frames.size()-1:
				seek(0)
			playing = not playing
			queue_redraw()
		_:
			if command.begins_with("case_"):
				select(command.get_slice("_",1).to_int())
			elif command.begins_with("variant_"):
				select(viewer.no,command.get_slice("_",1).to_int())
			elif command.begins_with("event_"):
				seek(command.get_slice("_",1).to_int())

func _input(ev: InputEvent) -> void:
	var cmd := ""
	if ev is InputEventKey and ev.pressed and not ev.echo:
		cmd = {KEY_ESCAPE:"close",KEY_F2:"close",KEY_UP:"up",KEY_DOWN:"down",
			KEY_LEFT:"back",KEY_RIGHT:"forward",KEY_HOME:"first",KEY_END:"end",
			KEY_SPACE:"play",KEY_ENTER:"play",KEY_TAB:"switch"}.get(ev.keycode,"")
	elif ev is InputEventMouseMotion:
		var over := action_at(ev.position-offset)
		if over!=hover:
			hover = over
			queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index==MOUSE_BUTTON_LEFT:
			cmd = action_at(ev.position-offset)
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			cmd = "up" if ev.button_index==MOUSE_BUTTON_WHEEL_UP else "down"
	elif ev is InputEventJoypadButton and ev.pressed:
		cmd = {JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_B:"close",
			JOY_BUTTON_DPAD_LEFT:"back",JOY_BUTTON_DPAD_RIGHT:"forward",JOY_BUTTON_A:"play",JOY_BUTTON_X:"switch"}.get(ev.button_index,"")
	get_viewport().set_input_as_handled()
	if cmd!="":
		act(cmd)

func _draw() -> void:
	if viewer.frames.is_empty():
		return
	hits.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("eaece3"))
	offset = (size-Vector2(1920,1080))*.5
	draw_set_transform(offset)
	_header()
	_catalog()
	_main()
	_diagram()
	_events_panel()
	_footer()

func _button(key: String, text: String, box: Rect2, fill: Color, color: Color, font := 21) -> void:
	hits[key] = box
	_panel(box,fill.lightened(.12) if hover==key else fill,7)
	_txt(box.get_center()+Vector2(0,font*.35),text,font,color,true)

func _header() -> void:
	draw_rect(Rect2(-offset.x,-offset.y,size.x,140+offset.y),NAVY)
	var c := Vector2(130,79)
	for scale_factor in [1.0,.68]:
		var pts := PackedVector2Array()
		for i in 5:
			pts.append(c+Vector2.UP.rotated(i*PI*.5)*34*scale_factor)
		draw_polyline(pts,FOAM,3,true)
	draw_circle(c,7,AMBER,true,-1,true)
	_txt(Vector2(188,77),"青汐高中",30,WHITE)
	_txt(Vector2(188,108),"棒球部   /   判例复核",18,FOAM)
	_txt(Vector2(554,92),Review.TEAM[0],27,WHITE,true)
	_txt(Vector2(706,96),str(state.score[0]),49,AMBER,true)
	_txt(Vector2(783,90),"–",31,FOAM,true)
	_txt(Vector2(860,96),str(state.score[1]),49,AMBER,true)
	_txt(Vector2(1015,92),Review.TEAM[1],27,WHITE,true)
	draw_line(Vector2(1131,56),Vector2(1131,107),MUTED,2)
	var phase := "终场" if state.finished else "%d 局%s"%[state.inning,"上" if state.side==0 else "下"]
	_txt(Vector2(1170,92),phase,26,FOAM)
	var current_outs: int = state.outs
	if index>0 and frame.ruling.status=="live":
		current_outs += frame.outs.size()
	for i in 3:
		var x := 1290+100*i
		_txt(Vector2(x,91),["B","S","O"][i],21,FOAM)
		_txt(Vector2(x+31,94),str([state.balls,state.strikes,current_outs][i]),30,WHITE)
	_button("close","Esc    返回训练" if host else "Esc    关闭",Rect2(1634,53,190,56),MUTED,WHITE)

func _catalog() -> void:
	_panel(Rect2(96,170,346,856),WHITE,14)
	_txt(Vector2(123,217),"规则判例",26,NAVY)
	_txt(Vector2(326,216),"%02d / 15"%viewer.no,21,GREY)
	draw_line(Vector2(122,240),Vector2(416,240),RULE,2)
	for i in 15:
		var rect := Rect2(108,251+i*50,322,48)
		var selected := i+1==viewer.no
		var key := "case_%d"%(i+1)
		hits[key] = rect
		if selected or key==hover:
			_panel(rect,TEAL if selected else MINT,7)
		var y := rect.position.y+32
		_txt(Vector2(126,y),"R%02d"%(i+1),19,AMBER if selected else GREY)
		_txt(Vector2(196,y),X.TITLES[i],22,WHITE if selected else NAVY)
		if selected:
			draw_circle(Vector2(405,y-8),5,AMBER,true,-1,true)

func _main() -> void:
	_txt(Vector2(482,216),"R%02d"%viewer.no,34,TEAL)
	_txt(Vector2(583,216),X.TITLES[viewer.no-1],38,NAVY)
	var p := viewer.pre
	var text := "投前   %d 局%s   /   %d 出局   /   %d 坏  %d 好      %s  投    %s  打"%[p.inning,
		"上" if p.side==0 else "下",p.outs,p.balls,p.strikes,viewer.name_of(p.pitcher),viewer.name_of(p.batter)]
	_txt(Vector2(484,253),text,20,GREY)
	var n := viewer.options.size()
	for i in n:
		var active := i==viewer.variant
		_button("variant_%d"%i,viewer.options[i],Rect2(1824-(n-i)*156+6,182,150,54),
			TEAL if active else WHITE,WHITE if active else NAVY)
	if n>0:
		_txt(Vector2(1700,264),"Tab   切换分支",18,GREY)

func _diamond(c: Vector2, radius: float, fill: Color) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 5:
		pts.append(c+Vector2.UP.rotated(i*PI*.5)*radius)
	draw_colored_polygon(pts,fill)
	return pts

func _field_point(p: Vector3) -> Vector2:
	return HOME+(Vector2(p.x,p.z)*8).limit_length(396)

func _arrow(a: Vector2, b: Vector2, color: Color, dashed: bool) -> void:
	if a.distance_to(b)<26:
		return
	var dir := a.direction_to(b)
	a += dir*12
	b -= dir*16
	if dashed:
		draw_line(a,b-dir*9,Color("79492a"),9,true)
		draw_dashed_line(a,b-dir*9,color,5,12,true)
	else:
		draw_line(a,b-dir*8,NAVY,7,true)
		draw_line(a,b-dir*8,color,4,true)
	draw_colored_polygon([b,b-dir*16+dir.orthogonal()*8,b-dir*16-dir.orthogonal()*8],color)

func _diagram() -> void:
	_panel(Rect2(480,285,800,542),DEEP,14)
	_txt(Vector2(508,329),"垒况示意",22,WHITE)
	var end := index==viewer.frames.size()-1
	_txt(Vector2(1116,329),"本球结束" if end else "事件 %02d"%index,19,FOAM)
	for i in 12:
		var a := Vector2.UP.rotated(-PI*.25+PI*i/24)
		var b := a.rotated(PI/24)
		draw_colored_polygon([HOME,HOME+a*404,HOME+b*404],Color("216c56") if i%2 else Color("24745a"))
	draw_arc(HOME,404,-PI*.75,-PI*.25,60,FOAM,3,true)
	var center := HOME-Vector2(0,155)
	var dirt := Color("c9905e")
	_diamond(center,167,dirt)
	_diamond(center,132,Color("327f62"))
	draw_circle(center,28,dirt,true,-1,true)
	draw_rect(Rect2(center-Vector2(9,3),Vector2(18,6)),WHITE)
	for i in 4:
		draw_circle(BASES[i],25,dirt,true,-1,true)
	for side in [-1,1]:
		draw_line(HOME,HOME+Vector2(side,-1)*291,WHITE,2.5,true)
	draw_polyline([HOME,BASES[1],BASES[2],BASES[3],HOME],Color("ffe3b9"),2.0,true)
	var ball := Vector2.ZERO
	var paths := {viewer.pre.batter:0}
	for i in 3:
		if viewer.pre.bases[i]!=0:
			paths[viewer.pre.bases[i]] = i+1
	var tags := {}
	for i in range(1,index+1):
		var row: Dictionary = viewer.frames[i]
		if row.pitch!=frame.pitch:
			continue
		var event: Dictionary = row.event
		match event.type:
			"contact": ball = HOME
			"control","deflect","ground","stop","wall","bag":
				var q := _field_point(event.pos)
				_arrow(ball,q,WHITE,false)
				ball = q
			"throw":
				_arrow(ball,BASES[event.target],WHITE,false)
				ball = BASES[event.target]
			"arrive":
				_arrow(BASES[paths[event.actor]],BASES[event.target],AMBER,true)
				paths[event.actor] = event.target
			"tag": tags[event.target] = ball
	var lineup: Array = state.bases
	if index>0 and frame.ruling.status=="live":
		lineup = frame.ruling.bases
	if end and frame.ruling.call in ["home_run","walk","ground_double"]:
		var origins := {viewer.pre.batter:0}
		for b in 3:
			if viewer.pre.bases[b]!=0:
				origins[viewer.pre.bases[b]] = b+1
		var legs := {}
		for uid in origins:
			var to: int = 4 if uid in frame.ruling.scorers else lineup.find(uid)+1
			for j in range(origins[uid],to):
				legs[j] = true
		for j in legs:
			_arrow(BASES[j],BASES[j+1],AMBER,true)
	for i in 4:
		var p: Vector2 = BASES[i]
		var uid: int = lineup[i-1] if i>0 else 0
		if i==0:
			draw_colored_polygon([p+Vector2(-13,-11),p+Vector2(13,-11),p+Vector2(13,2),p+Vector2(0,13),p+Vector2(-13,2)],WHITE)
		else:
			_diamond(p,15,AMBER if uid else WHITE)
			if uid:
				draw_arc(p,23,0,TAU,40,AMBER,3,true)
		var pos: Vector2 = p+[Vector2(0,48),Vector2(87,0),Vector2(0,-48),Vector2(-87,0)][i]
		var label: String = Review.BASE[i]
		if i>0:
			var starter: int = viewer.pre.bases[i-1] if not end else 0
			label += "  "+viewer.name_of(uid) if uid else ("  "+viewer.name_of(starter)+"离垒" if starter else "")
		_panel(Rect2(pos-Vector2(70,20),Vector2(140,40)),Color("0c333ad9"),6)
		_txt(pos+Vector2(0,7),label,18,AMBER if uid else WHITE,true)
	if ball!=Vector2.ZERO:
		draw_circle(ball,10,NAVY,true,-1,true)
		draw_circle(ball,7,WHITE,true,-1,true)
	for item in frame.outs:
		var p: Vector2 = BASES[item.target] if item.target>0 else tags.get(item.id,HOME)
		p += Vector2(-31,0) if item.target==2 else Vector2(0,-28)
		draw_circle(p,18,RED,true,-1,true)
		for sign_x in [-1,1]:
			var v := Vector2(sign_x*7,7)
			draw_line(p-v,p+v,WHITE,4,true)
	_txt(Vector2(512,793),"●  占垒",17,AMBER)
	_txt(Vector2(627,793),"×  出局",17,Color("ffa58d"))
	_txt(Vector2(1084,793),"白线球路   黄线进垒",17,FOAM)
	if index>0 and frame.event.type=="plate":
		_plate(frame.event.pos)

func _plate(pos: Vector3) -> void:
	var p := Vector2(612,696)
	_panel(Rect2(p-Vector2(105,75),Vector2(210,150)),NAVY,9)
	var scale_m := 146.0
	var half := Vector2(D.WIDTH*.5,.30)*scale_m
	draw_rect(Rect2(p-half-Vector2(0,14),half*2),FOAM,false,2)
	draw_circle(p+Vector2(pos.x*scale_m,(.8-pos.y)*scale_m-14),D.RADIUS*scale_m,AMBER,true,-1,true)
	_txt(p+Vector2(0,58),"横向 %+.2f cm"%(pos.x*100),17,WHITE,true)

func _events_panel() -> void:
	_panel(Rect2(1300,285,524,542),WHITE,14)
	_txt(Vector2(1332,330),"事件记录",25,NAVY)
	_txt(Vector2(1685,329),"出手后 / 秒",18,GREY)
	draw_line(Vector2(1332,349),Vector2(1794,349),RULE,2)
	var count := viewer.frames.size()
	var step := minf(55,451.0/count)
	for i in count:
		var box := Rect2(1312,358+i*step,500,step-1)
		var y := box.get_center().y
		var row: Dictionary = viewer.frames[i]
		var event: Dictionary = row.event
		var key := "event_%d"%i
		hits[key] = box
		if index==i or key==hover:
			_panel(box,MINT if index==i else Color("edf3f0"),6)
		if i>0:
			draw_line(Vector2(1343,y-step+6),Vector2(1343,y-5),TEAL if i<=index else RULE,2,true)
		draw_circle(Vector2(1343,y),6 if i==index else 4,TEAL if i<=index else RULE,true,-1,true)
		var color := TEAL if index==i else NAVY if i<index else GREY
		var label: String = row.label
		if viewer.no==2 and i>0:
			label = "第 %d 球    "%row.pitch+label
		_txt(Vector2(1368,y+7),label,20,color)
		_txt(Vector2(1757,y+7),"—" if i==0 else "%.2f"%event.time,20,color,true)

	if count<=6 and index==count-1:
		var stats: Dictionary = frame.stats
		_panel(Rect2(1324,688,476,120),Color("eff3eb"),8)
		var scoreboard := "本例记录     %s"%Review.TEAM[viewer.pre.side]
		if frame.ruling.scorers.size()>0:
			scoreboard = "得分    "
			for uid in frame.ruling.scorers:
				scoreboard += viewer.name_of(uid)+"    "
		_txt(Vector2(1346,727),scoreboard,20,TEAL)
		for j in 6:
			var stat: String = ["PA","AB","H","BB","K","RBI"][j]
			_txt(Vector2(1365+j*77,758),stat,16,GREY,true)
			_txt(Vector2(1365+j*77,790),str(stats[stat]),23,NAVY,true)

func _footer() -> void:
	_panel(Rect2(480,846,1344,180),WHITE,14)
	var answer := viewer.verdict(frame.ruling)
	_txt(Vector2(510,897),answer[0],31,TEAL)
	_txt(Vector2(510,942),answer[1],22,NAVY)
	var next := "当前打者  "+viewer.name_of(state.batter)
	if state.finished:
		next = "平局" if state.winner<0 else Review.TEAM[state.winner]+" 获胜"
	elif index>0 and frame.ruling.status=="committed":
		next = "下一棒  "+viewer.name_of(state.batter) if frame.ruling.completed else "继续打席  "+viewer.name_of(state.batter)
	var line: Array = state.lines[-1]
	var bottom := "×" if line[1]==-1 else "—" if line[1]==null else str(line[1])
	var label := "%s       第 %d 局   %s  /  %s       本例用球  %d"%[next,state.inning,str(line[0]),bottom,state.pitch_count[1-viewer.pre.side]]
	_txt(Vector2(510,990),label,19,GREY)
	_button("first","起点",Rect2(1234,883,88,62),MINT,DEEP)
	_button("back","上一步",Rect2(1330,883,106,62),MINT,DEEP)
	var caption := "暂停" if playing else "重播" if index==viewer.frames.size()-1 else "播放"
	_button("play",caption,Rect2(1444,883,136,62),AMBER,NAVY,24)
	_button("forward","下一步",Rect2(1588,883,106,62),MINT,DEEP)
	_button("end","结果",Rect2(1702,883,92,62),MINT,DEEP)
	_txt(Vector2(1514,988),"↑ ↓  选判例          ← →  逐步          空格  播放 / 暂停",19,GREY,true)
