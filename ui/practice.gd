extends "res://ui/instruments.gd"

const Drill = preload("res://simulation/practice.gd")
const Pitch = preload("res://simulation/pitch.gd")
const Swing = preload("res://simulation/swing.gd")
const Flight = preload("res://simulation/batted_ball.gd")
const LIGHT := Color("a7f3da")
const ORANGE := Color("ff9b64")
const SUB := Color("bad2d6")
const DARK := Color("081f2df8")
const SEA := Color("0d726d")
const SPEED := ["1.0×","0.8×","0.65×"]
var d: Drill
var left: Vector2
var right: Vector2
var bottom: float
var mid: float
var waiting: bool
var hot: bool

func key(keyboard: String, controller: String) -> String:
	return controller if game.pad else keyboard

func _draw() -> void:
	if not game or not game.session:
		return
	d = game.session
	hits.clear()
	left = size*.05
	right = Vector2(size.x-left.x,left.y)
	bottom = size.y-left.y
	mid = size.x*.50
	waiting = d.ready()
	hot = d.state == Drill.PLAY and not d.resolved
	if game.tracking:
		_ball_flight()
	elif not d.resolved:
		_guide()
		if hot:
			_track_ball()
	elif d.path:
		_track_hit()
	else:
		_zone()
		_marker(_screen(d.pitch.actual),GOLD,10)
	_header()
	if waiting and not game.pad:
		_btn(Vector2(left.x,bottom-59),208,59,"review","F2    判例复核",false,21)
		_btn(Vector2(left.x,bottom-128),208,59,"live","F3    末局攻防",false,21)
		_btn(Vector2(left.x,bottom-197),208,59,"title","F4    回标题",false,21)
	if d.resolved:
		_result()
	elif d.batting:
		if waiting:
			_choices()
		elif d.rhythm:
			_timing()
		_batting()
	else:
		if d.state == Drill.SELECT:
			_choices()
		elif not hot:
			_pitch_panel()
		_throwing()
	if d.notice_left>0:
		_tag(Vector2(mid,bottom-153),d.notice,GOLD)
	if d.paused:
		hits.clear()
		_overlay()

func _btn(p: Vector2, w: float, h: float, cmd: String, text: String, selected := false,
		fs := 21, primary := false) -> void:
	var rect := Rect2(p,Vector2(w,h))
	hits[cmd] = rect
	var hover: bool = not game.pad and rect.has_point(get_local_mouse_position())
	var fill := SEA if selected else MUTED if hover else INK
	if primary:
		fill = Color("ffdb95") if hover else GOLD
	_panel(rect,fill,7)
	_txt(p+Vector2(w*.5,h*.5+fs*.35),text,fs,DARK if primary else CLOUD,true)

func _tag(center: Vector2, text: String, color := CLOUD, fs := 21) -> void:
	var w := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+38
	_panel(Rect2(center-Vector2(w/2,23),Vector2(w,46)),INK)
	_txt(center+Vector2(0,fs*.35),text,fs,color,true)

func _diamond(center: Vector2, radius: float, color: Color, stroke: float) -> void:
	var line := PackedVector2Array()
	for i in 5:
		line.append(center+Vector2.UP.rotated(i*PI*.5)*radius)
	draw_polyline(line,color,stroke,true)

func _marker(p: Vector2, color: Color, radius: float) -> void:
	_diamond(p,radius,DARK,5)
	_diamond(p,radius,color,2.7)
	draw_circle(p,2.8,color,true,-1,true)

func _rule(p: Vector2, w: float) -> void:
	draw_line(p,p+Vector2(w,0),Color("62909b77"),1.5,true)

func _header() -> void:
	var p := left
	_panel(Rect2(p,Vector2(244,66)),DARK)
	var emblem := p+Vector2(34,33)
	_diamond(emblem,18,FOAM,3)
	draw_circle(emblem,5,GOLD,true,-1,true)
	_txt(p+Vector2(64,42),"青汐高中",26)
	_txt(p+Vector2(183,41),"训练",20,FOAM)
	p.x += 250
	if waiting:
		_btn(p,146,66,"batter","打击训练",d.batting,23)
		_btn(p+Vector2(151,0),146,66,"pitcher","投球训练",not d.batting,23)
		_tag(p+Vector2(378,33),key("Tab","RB")+"  切换",CLOUD,18)
		var x := right-Vector2(592,0)
		_btn(x,127,60,"pace",key("V","↓")+"  "+SPEED[d.pace])
		_btn(x+Vector2(133,0),149,60,"predict",key("F","L3")+"  落点 "+("开" if d.predict else "关"),d.predict,20)
		_btn(x+Vector2(288,0),149,60,"rhythm",key("G","R3")+"  节奏 "+("开" if d.rhythm else "关"),d.rhythm,20)
		_btn(x+Vector2(443,0),149,60,"stats",key("Q","View")+"  本组数据",false,19)
	else:
		_panel(Rect2(p,Vector2(275,66)),INK)
		_txt(p+Vector2(18,42),"打击训练" if d.batting else "投球训练",23)
		_txt(p+Vector2(143,42),"第 %02d 球"%(d.sequence+int(d.state!=Drill.PLAY)),21,FOAM)
		_btn(right-Vector2(145,0),145,58,"pause",key("Esc","Menu")+"  暂停")
		if d.focus.active>0:
			_tag(right-Vector2(268,-29),"集中   0.65×",GOLD)
			var a := right-Vector2(330,-55)
			draw_line(a,a+Vector2(124*d.focus.active/.35,0),GOLD,4,true)
		else:
			_tag(right-Vector2(228,-29),SPEED[d.pace],FOAM)

func _choices() -> void:
	var p := Vector2(right.x-354,size.y*.458)
	_panel(Rect2(p,Vector2(354,356)),INK,12)
	_txt(p+Vector2(22,40),"固定来球" if d.batting else "选择球种",25)
	_txt(p+Vector2(208,39),("已打 %02d / 10"%d.group.size()) if d.batting else "满体力练习",18,FOAM)
	for i in 3:
		var q := p+Vector2(11,60+78*i)
		var box := Rect2(q,Vector2(332,72))
		var active := d.kind==i and d.batting
		hits["s%d"%i] = box
		if active or box.has_point(get_local_mouse_position()):
			_panel(box,SEA if active else MUTED,6)
		var accent := GOLD if active else FOAM
		_panel(Rect2(q+Vector2(12,17),Vector2(38,38)),accent,5)
		_txt(q+Vector2(31,44),key(str(i+1),["←","↑","→"][i]),22,DARK,true)
		_txt(q+Vector2(65,31),Pitch.NAMES[i],23)
		var desc: String = ["内移 · 上浮","外滑 · 下沉","内移 · 减速"][i]
		var km := Pitch.speed_for(i,1)*3.6
		_txt(q+Vector2(66,58),desc if d.batting else desc+"  耗力 %.1f"%Pitch.COST[i],16,SUB)
		var value := "%.1f"%km if d.batting else "%.0f–%.0f"%[km*.9,km]
		_txt(q+Vector2(253,32),value,23,accent,true)
		_txt(q+Vector2(253,55),"km/h",15,SUB,true)
	_rule(p+Vector2(20,301),314)
	var note := "滚轮切换球种" if not game.pad else "十字键切换球种"
	if d.history and not d.batting:
		note = "近三球   "
		for pitch in d.history:
			note += Pitch.NAMES[pitch.kind]+"   "
	elif d.batting:
		note = ("金色菱形  ·  预计击球点" if d.predict else "落点已隐藏   "+key("F","L3")+"  显示")
	_txt(p+Vector2(23,335),note,18,FOAM)

func _bat_skill() -> float:
	return 50.0

func _assisted() -> bool:
	return false

func _axis_multiplier() -> float:
	return 1.

func _guide() -> void:
	_zone()
	if d.batting:
		var mode := d.swing.mode
		var center := _screen(d.aim)
		var scale_x := center.distance_to(_screen(d.aim+Vector3.RIGHT*.1))/.1
		var scale_y := center.distance_to(_screen(d.aim+Vector3.UP*.1))/.1
		var axes := Vector2(scale_x,scale_y)*_axis_multiplier()
		if d.predict:
			var point := d.pitch.contact
			point.z = D.FRONT
			_marker(_screen(point),GOLD,11)
		if mode==Swing.TAKE:
			_ellipse(center,axes*Swing.radii(Swing.POWER,_bat_skill())*.01,Color("fffce7b3"),1.5)
		_ellipse(center,axes*Swing.radii(maxi(mode,1),_bat_skill(),_assisted())*.01,GOLD if mode==Swing.POWER else LIGHT,3.1)
		for sign_x in [-1,1]:
			var offset := axes.x*.01*Swing.radii(maxi(mode,1),_bat_skill(),_assisted()).x
			draw_line(center+Vector2(sign_x*(offset-7),0),center+Vector2(sign_x*(offset+12),0),CLOUD,3,true)
		draw_circle(center,3,CLOUD,true,-1,true)
	elif d.state != Drill.SELECT:
		var p := _screen(d.aim)
		draw_arc(p,12,0,TAU,40,DARK,5,true)
		draw_arc(p,12,0,TAU,40,GOLD,3,true)
		draw_circle(p,3,GOLD,true,-1,true)

func _ellipse(center: Vector2, axes: Vector2, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 65:
		pts.append(center+Vector2.RIGHT.rotated(TAU*i/64)*axes)
	draw_polyline(pts,Color("093443ac"),width+2,true)
	draw_polyline(pts,color,width,true)

func _timing() -> void:
	if d.swing.mode != Swing.TAKE:
		return
	var origin := Vector2(mid-202,bottom-185)
	var w := 404.0
	_panel(Rect2(origin,Vector2(w,76)),INK)
	_txt(origin+Vector2(15,27),"挥棒时机",18,FOAM)
	var text := "等待出手" if game.visual_time<0 else "上强挥  下普通"
	_txt(origin+Vector2(253,27),text,18,CLOUD)
	var x := origin+Vector2(18,51)
	var scale_s := (w-36)/d.pitch.contact_time
	draw_line(x,x+Vector2(w-36,0),MUTED,10,true)
	for mode in [Swing.NORMAL,Swing.POWER]:
		var offset := -6.0 if mode==Swing.POWER else 6.0
		var q := x+Vector2(scale_s*(d.pitch.contact_time-Swing.LEAD[mode]),offset)
		var span: float = scale_s*Swing.WINDOW[mode]/1000*(1.15 if _assisted() and mode==Swing.NORMAL else 1.0)
		var color := GOLD if mode==Swing.POWER else LIGHT
		draw_line(q-Vector2(span,0),q+Vector2(span,0),Color(color,.62),8,true)
		draw_line(q-Vector2(0,5),q+Vector2(0,5),color,4,true)
	var marker := x+Vector2(scale_s*maxf(0,game.visual_time),0)
	draw_line(marker-Vector2(0,17),marker+Vector2(0,17),CLOUD,4,true)

func _batting() -> void:
	var base := Vector2(mid,bottom-69)
	if waiting:
		_btn(base-Vector2(145,77),290,61,"enter",key("Enter","A")+"   开始投球",false,24,true)
	else:
		var label := "等出手" if game.visual_time<0 else "看球"
		if d.swing.mode!=Swing.TAKE:
			label = ["","普通挥棒","强力挥棒","短打就位"][d.swing.mode]
		if d.swing.mode!=Swing.TAKE or not d.rhythm:
			_tag(base-Vector2(0,73),label,GOLD)
	var instructions := [[key("鼠标","左摇杆"),"瞄准"],[key("左键","A"),"普通"],[key("右键","X"),"强挥"],[key("Shift","LB"),"按住短打"],[key("空格","LT"),"按住集中"]]
	var w := 920.0
	var x := base-Vector2(w*.50,0)
	_panel(Rect2(x,Vector2(w,69)),INK)
	for item in instructions:
		var width := 78.0 if item[0].length()>3 or item[0]=="左摇杆" else 62.0
		var active: bool = (item[1]=="按住集中" and d.focus.active>0) or (item[1]=="按住短打" and d.swing.mode==Swing.BUNT)
		_panel(Rect2(x+Vector2(17,15),Vector2(width,40)),GOLD if active else MUTED,5)
		_txt(x+Vector2(17+width/2,42),item[0],19,DARK if active else CLOUD,true)
		_txt(x+Vector2(width+28,43),item[1],21,FOAM if item[1]!="强挥" else GOLD)
		x.x += 198 if item[1]=="按住短打" else 167

func _inset_center() -> Vector2:
	return Vector2(size.x*.95-226,size.y*.49)

func on_inset(point: Vector2) -> bool:
	return game.session.state == Drill.AIM and Rect2(_inset_center()-Vector2(224,284),Vector2(448,575)).has_point(point)

func inset_target(point: Vector2) -> Vector3:
	var value := (point-_inset_center())/336.0
	return Vector3(-value.x,.85-value.y,D.FRONT)

func _plate_map(c: Vector2, scale_m: float) -> void:
	var zone := Rect2(c+Vector2(-D.WIDTH*.5,-.25)*scale_m,Vector2(D.WIDTH,.60)*scale_m)
	draw_rect(zone,Color("255564a0"))
	draw_rect(zone,CLOUD,false,2.0,true)
	for i in range(1,3):
		var a := Vector2(zone.size.x*i/3,0)
		var b := Vector2(0,zone.size.y*i/3)
		draw_dashed_line(zone.position+a,zone.end-(Vector2(zone.size.x,0)-a),FOAM,1.4,6)
		draw_dashed_line(zone.position+b,zone.end-(Vector2(0,zone.size.y)-b),FOAM,1.4,6)

func _dot(c: Vector2, pos: Vector3, scale_m: float, flip := -1.0) -> Vector2:
	return c+Vector2(pos.x*flip,.85-pos.y)*scale_m

func _pitch_values() -> Dictionary:
	return {"kind":d.kind,"vmax":140.0,"control":50.0,"stamina":1.0}

func _pitch_panel() -> void:
	var c := _inset_center()
	var p := c-Vector2(226,310)
	_panel(Rect2(p,Vector2(452,645)),INK,12)
	var profile := _pitch_values()
	_txt(p+Vector2(24,43),Pitch.LABELS[profile.kind],26)
	var km := Pitch.speed_for(profile.kind,1,profile.get("effective",profile.stamina),profile.vmax)*3.6
	_txt(p+Vector2(200,42),"%.1f – %.1f  km/h"%[km*.90,km],21,FOAM)
	var area := Rect2(c-Vector2(168,235.2),Vector2(336,470.4))
	draw_rect(area,Color("143848"))
	draw_rect(area,MUTED,false,2)
	_plate_map(c,336)
	var q := _dot(c,d.aim,336)
	var release_error := d.reading-Pitch.MARK if d.state==Drill.RETURNING else 0.0
	var radius := maxf(.02,Pitch.radius(d.power,release_error,profile.stamina,profile.control)*profile.get("radius",1.))
	draw_circle(q,radius*336,Color("fccc6833"),true,-1,true)
	draw_arc(q,radius*336,0,TAU,55,GOLD,2.4,true)
	_marker(q,GOLD,9)
	_txt(c+Vector2(0,276),"目标    横向 %+.0f cm     高 %.0f cm"%[d.aim.x*100,d.aim.y*100],20,CLOUD,true)
	_txt(c+Vector2(0,310),"预计散布半径  %.1f cm   /   体力 %.0f%%"%[radius*100,profile.stamina*100],19,FOAM,true)

func _aim_hint() -> String:
	return "  瞄准本垒或放大区      "

func _throwing() -> void:
	var center := Vector2(mid,bottom-36)
	var confirm := key("左键","A")
	match d.state:
		Drill.SELECT:
			_tag(center,key("1 – 3 或滚轮","十字键")+"   选择球种",GOLD,24)
		Drill.AIM:
			_tag(center,key("鼠标","左摇杆")+_aim_hint()+confirm+"  蓄力      "+key("右键","B")+"  取消",CLOUD,22)
		Drill.CHARGE,Drill.RETURNING:
			var charging := d.state==Drill.CHARGE
			var value := d.power if charging else d.reading
			var p := center-Vector2(351,116)
			_panel(Rect2(p,Vector2(702,152)),DARK)
			_txt(p+Vector2(24,42),"02   锁定力度" if charging else "03   定出手",25)
			_txt(p+Vector2(525,41),("%.0f%%"%(100*value)) if charging else ("%.2f"%value),24,GOLD)
			var bar := p+Vector2(25,73)
			draw_line(bar,bar+Vector2(652,0),MUTED,16,true)
			draw_line(bar,bar+Vector2(652*value,0),LIGHT if charging else GOLD,16,true)
			if not charging:
				var mark := bar+Vector2(652*Pitch.MARK,0)
				draw_line(mark-Vector2(0,22),mark+Vector2(0,22),CLOUD,5,true)
			draw_circle(bar+Vector2(652*value,0),10,CLOUD,true,-1,true)
			_txt(p+Vector2(25,129),confirm+("   锁定力度，越满球速越快" if charging else "   回落至白线时按下    目标 0.35"),21,FOAM)
		Drill.PLAY:
			_tag(center,"%s     %.1f km/h"%[Pitch.NAMES[d.kind],d.pitch.launch.length()*3.6],CLOUD)

func _track_hit() -> void:
	var ball: Vector3 = game.lineup.ball.position
	var pos := _screen(ball)
	var radius := maxf(6,_screen(ball+game.camera.global_basis.x*D.RADIUS).distance_to(pos))
	draw_arc(pos,radius+2,0,TAU,32,DARK,2.8,true)
	draw_circle(pos,radius,CLOUD,true,-1,true)

func _ball_flight() -> void:
	var after: float = game.visual_time-d.pitch.contact_time
	var ground := game.lineup.ball.position as Vector3
	ground.y = .02
	var pos := _screen(game.lineup.ball.position)
	var base := _screen(ground)
	if pos.distance_to(base)>18:
		draw_dashed_line(base,pos,Color("ffffe6ac"),2,8)
	_ellipse(base,Vector2(16,8),GOLD,2.5)
	var a := pos
	for i in range(1,19):
		var b := _screen(d.path.position_at(after-i*.022))
		draw_line(a,b,Color(1,.88,.50,.84-i*.045),6-i*.23,true)
		a = b
	_track_hit()
	_spray_chart(after)
	if after>=d.path.flight_time:
		var where := _screen(d.path.landing)
		_ellipse(where,Vector2(24,12),CLOUD,2.8)
		_tag(where-Vector2(0,54),"落点   %.1f m"%Flight.distance(d.path.landing),GOLD)

func _spray_chart(after: float) -> void:
	var p := left+Vector2(0,111)
	_panel(Rect2(p,Vector2(288,230)),INK,11)
	var home := p+Vector2(144,190)
	var fence := PackedVector2Array([home])
	for i in 61:
		var point := D.edge(deg_to_rad(i*1.5-45))
		fence.append(home+Vector2(point.x,point.z)*1.32)
	fence.append(home)
	draw_colored_polygon(fence,Color("256652"))
	draw_polyline(fence,FOAM,1.8,true)
	_diamond(home-Vector2(0,D.CORNER*1.32),D.CORNER*1.32,CLOUD,1.6)
	var ball := d.path.position_at(minf(after,d.path.flight_time))
	var to := home+Vector2(ball.x,ball.z)*1.32
	draw_line(home,to,GOLD,2.8,true)
	draw_circle(to,6,GOLD,true,-1,true)
	draw_circle(to,2.9,DARK,true,-1,true)
	_txt(p+Vector2(144,26),"中外野",16,SUB,true)
	_txt(p+Vector2(15,84),"左",17,SUB)
	_txt(p+Vector2(253,84),"右",17,SUB)
	_txt(p+Vector2(144,218),"本垒",16,SUB,true)

func _outcome() -> String:
	if not d.batting or d.swing.mode==Swing.TAKE:
		return "好球" if d.strike_zone else "坏球"
	if not d.path:
		return "短打挥空" if d.swing.mode==Swing.BUNT else "挥空"
	if d.swing.mode==Swing.BUNT:
		return "短打触球"
	if game.visual_time>=d.ruling.last_time:
		if d.ruling.call=="foul":
			return "界外球"
		if d.ruling.call=="home_run":
			return "全垒打"
		if d.ruling.call=="ground_double":
			return "场地二垒打"
	return "棒芯击球" if d.swing.barrel() else "击中"

func _timing_text() -> String:
	var s := d.swing
	if not d.batting:
		var ms := -d.pitch.error*Pitch.RETURN*1000
		return "出手准确" if absf(ms)<.5 else "出手%s %.0f ms"%["偏早" if ms<0 else "偏晚",absf(ms)]
	if s.mode==Swing.TAKE:
		return "目送进框" if d.strike_zone else "忍住坏球"
	if s.mode==Swing.BUNT:
		return "短打已就位" if s.in_time else "举棒晚了 %.0f ms"%s.delta_ms
	return "准时出棒" if absf(s.delta_ms)<.5 else "%s %.0f ms"%["偏早" if s.delta_ms<0 else "偏晚",absf(s.delta_ms)]

func _result() -> void:
	var p := right+Vector2(-391,115)
	var s := d.swing
	var pitch := d.pitch
	var accent := GOLD if d.path else LIGHT
	_panel(Rect2(p,Vector2(391,453)),DARK,11)
	_panel(Rect2(p,Vector2(7,76)),accent,3)
	_txt(p+Vector2(24,52),_outcome(),35,accent)
	_txt(p+Vector2(211,50),_timing_text(),21)
	_rule(p+Vector2(22,76),347)
	_txt(p+Vector2(24,116),"来球     %s   %.1f km/h"%[Pitch.NAMES[pitch.kind],pitch.launch.length()*3.6],22,SUB)
	if d.path:
		_txt(p+Vector2(23,177),"%.1f"%[s.exit_speed*3.6],43)
		_txt(p+Vector2(158,173),"km/h    击球初速",20,FOAM)
		_txt(p+Vector2(24,223),"仰角  %+.1f°     方向  %+.1f°"%[s.elevation,s.spray],22)
		_txt(p+Vector2(24,263),"回旋  %.0f rpm"%s.rpm,21)
		if s.mode!=Swing.BUNT:
			_txt(p+Vector2(239,263),"Q  %.2f"%s.quality,21,GOLD)
		_rule(p+Vector2(22,288),347)
		var traveled := Flight.distance(game.lineup.ball.position)
		var landed: bool = game.visual_time-pitch.contact_time>=d.path.flight_time
		var dist := Flight.distance(d.path.landing) if landed else traveled
		_txt(p+Vector2(24,336),("首落点" if landed else "已飞行")+"   %.1f m"%dist,25,FOAM)
		_txt(p+Vector2(24,383),"球心相对准星",18,SUB)
		_txt(p+Vector2(24,421),"横 %+.1f cm    竖 %+.1f cm"%[s.diff.x,s.diff.y],22)
	else:
		_result_map(p)
	if d.state==Drill.REVIEW:
		var label := "下一球" if d.batting else "再投一球"
		_btn(Vector2(mid-312,bottom-69),298,69,"enter",key("Enter","A")+"   "+label,false,23,true)
		_btn(Vector2(mid+10,bottom-69),302,69,"retry",key("R","Y")+("   重投上一球" if d.batting else "   打刚才这球"),true,22)

func _result_map(p: Vector2) -> void:
	var c := p+Vector2(110,282)
	var s := d.swing
	var pitch := d.pitch
	var flip := 1.0 if d.batting else -1.0
	_plate_map(c,165)
	var point := _dot(c,pitch.actual,165,flip)
	if not d.batting or s.mode!=Swing.TAKE:
		var aim := _dot(c,s.aim if d.batting else pitch.planned,165,flip)
		draw_line(aim,point,FOAM,2,true)
		draw_arc(aim,12,0,TAU,26,LIGHT,3,true)
		_txt(p+Vector2(243,206),"准星" if d.batting else "计划点",20,FOAM)
		draw_arc(p+Vector2(225,198),8,0,TAU,24,LIGHT,2.5,true)
	_marker(point,GOLD,8)
	_marker(p+Vector2(225,238),GOLD,8)
	_txt(p+Vector2(243,246),"实际点",20,GOLD)
	var error := s.diff if d.batting else 100*Vector2(pitch.offset.x,pitch.offset.y)
	if d.batting and s.mode==Swing.TAKE:
		error = Vector2(pitch.actual.x,pitch.actual.y-.8)*100
		_txt(p+Vector2(217,291),"相对框中心",18,SUB)
	else:
		_txt(p+Vector2(217,291),"落点偏差",18,SUB)
	_txt(p+Vector2(217,327),"横  %+.1f cm"%error.x,20)
	_txt(p+Vector2(217,359),"竖  %+.1f cm"%error.y,20)
	_rule(p+Vector2(22,381),347)
	var note := "体力 100%%     力度 %.0f%%     读数 %.2f"%[pitch.power*100,pitch.error+Pitch.MARK]
	if d.batting:
		note = "球心高度  %.0f cm"%(pitch.actual.y*100)
		if s.mode!=Swing.TAKE:
			note = "向%s移准星 %.1f cm"%["上" if error.y>0 else "下",absf(error.y)]
			if absf(error.x)>absf(error.y)*1.8:
				note = "向%s移准星 %.1f cm"%["右" if error.x>0 else "左",absf(error.x)]
			if not s.in_time:
				note = "下一球%s一点出棒"%("早" if s.delta_ms>0 else "晚")
	_txt(p+Vector2(24,425),note,19,FOAM)

func _overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("06172299"))
	var p := size*.5-Vector2(351,287)
	_panel(Rect2(p,Vector2(702,574)),DARK,13)
	_txt(p+Vector2(34,62),"本组打击数据" if game.show_stats else "训练暂停",32)
	_txt(p+Vector2(508,60),"已打   %02d / 10"%d.group.size(),22,GOLD)
	var summary := d.stats()
	var labels := ["好球出棒率","坏球忍住率","击球率","出棒时间差中位数","平均偏差   横 / 竖"]
	var i := 0
	for field in ["strike","hold","contact","median","bias"]:
		var q := p+Vector2(34,94+i*58)
		_rule(q,634)
		_txt(q+Vector2(0,37),labels[i],22,SUB)
		_txt(q+Vector2(385,37),summary[field],23,CLOUD)
		i += 1
	_txt(p+Vector2(34,420),"时间差为正表示偏晚。偏差为正表示球在准星右侧或上方。",19,FOAM)
	_txt(p+Vector2(34,456),"每 10 球一组，下一球自动开始新组。训练不扣体力。",19,SUB)
	_btn(p+Vector2(34,487),634,59,"resume",key("Enter","A")+"   继续训练",false,23,true)
