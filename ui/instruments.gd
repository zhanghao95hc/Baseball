extends Control


func _screen(pos: Vector3) -> Vector2:
	return game.camera.unproject_position(pos)

func _zone() -> void:
	var line := PackedVector2Array()
	for point in D.zone():
		line.append(_screen(point))
	line.append(line[0])
	draw_polyline(line,Color("10344285"),4,true)
	draw_polyline(line,Color("fffde8d3"),2,true)
	var p := _screen(D.TARGET)
	for i in 4:
		var v := Vector2(1,0).rotated(i*PI/2)
		draw_line(p+v*4,p+v*11,GOLD,2,true)
	if game.measuring:
		for i in 2:
			var k := (i+1)/3.0
			var a := line[0].lerp(line[3],k)
			var b := line[1].lerp(line[2],k)
			draw_line(a,b,Color("ffffff69"),1.4,true)
			draw_line(line[0].lerp(line[1],k),line[3].lerp(line[2],k),Color("ffffff69"),1.4,true)

func _track_ball() -> void:
	var r: Players = game.lineup
	var age := r.time - Players.RELEASE
	if age<0 or age>r.flight.glove_time:
		return
	var pos := _screen(r.ball.position)
	if not get_viewport_rect().has_point(pos):
		return
	var base := _screen(r.ball.position+game.camera.global_basis.x*D.RADIUS)
	var radius := maxf(pos.distance_to(base),4.5)
	var tail := PackedVector2Array()
	for i in 6:
		tail.append(_screen(r.flight.position_at(age-i*.004)))
	for i in 5:
		draw_line(tail[i],tail[i+1],Color(1,.94,.69,.29-i*.05),radius*.85,true)
	draw_arc(pos,radius+1.5,0,TAU,32,Color("12364da6"),2.5,true)
	if radius<=6:
		draw_circle(pos,radius,CLOUD,true,-1,true)
	if game.measuring:
		var ground := _screen(Vector3(r.ball.position.x,0,r.ball.position.z))
		draw_dashed_line(pos,ground,Color("ffffffae"),1.4,6)
		draw_circle(ground,4,GOLD)

func _pin(point: Vector3, text: String, delta: Vector2) -> void:
	if game.camera.is_position_behind(point):
		return
	var o := _screen(point)
	if not Rect2(Vector2.ZERO,size).has_point(o):
		return
	var width := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+30
	var target := o+delta
	target.x = clampf(target.x,size.x*.05+width*.5,size.x*.95-width*.5)
	target.y = clampf(target.y,size.y*.05+95,size.y*.95-145)
	draw_line(o,target,Color("143745cc"),4,true)
	draw_line(o,target,CLOUD,1.4,true)
	draw_circle(o,6,INK,true,-1,true)
	draw_circle(o,4,GOLD,true,-1,true)
	_panel(Rect2(target-Vector2(width*.5,19),Vector2(width,38)),INK,5)
	_txt(target+Vector2(0,7),text,19,CLOUD,true)

func _measures() -> void:
	var rigs: Players = game.lineup
	var marks = game.park.anchors
	match game.view:
		2:
			_pin(marks["左外野"].position,"左外野   98 m",Vector2(-82,-48))
			_pin(marks["中外野"].position,"中外野   120 m   /   墙高 3.2 m",Vector2(0,-64))
			_pin(marks["右外野"].position,"右外野   98 m",Vector2(82,-48))
			_pin(D.FIRST,"一垒   27.432 m",Vector2(143,36))
			_pin(D.SECOND,"二垒   38.795 m",Vector2(0,-67))
			_pin(D.THIRD,"三垒   27.432 m",Vector2(-143,36))
			_pin(D.RUBBER,"投手板   18.4404 m",Vector2(187,-51))
			_pin(Vector3.ZERO,"本垒   0 m",Vector2(-164,-35))
		0,1:
			_pin(rigs.release_point,"出手点",Vector2(-120,-85))
			_pin(D.TARGET,"本垒前沿   0.4318 m",Vector2(227,61))
		3:
			_pin(Vector3(0,.8,D.CONTACT),"击球面   0.5500 m",Vector2(185,-151))
			_pin(D.TARGET,"本垒前沿   0.4318 m",Vector2(183,126))
			_pin(rigs.mitt_point,"手套接球点",Vector2(-395,-46))
	if not game.measuring:
		return
	# Tick marks are measured from the release plane along the pitch depth.
	var route := rigs.flight.samples
	var previous := rigs.release_point
	for distance in range(1,18):
		var z := rigs.release_point.z + distance
		if z>D.FRONT:
			z=D.FRONT
		var p := rigs.flight.position_at(rigs.flight.crossing(route,z))
		if not game.camera.is_position_behind(previous) and not game.camera.is_position_behind(p):
			draw_line(_screen(previous),_screen(p),Color("ffd077cb"),2,true)
			draw_circle(_screen(p),4 if distance%5==0 else 2.3,GOLD,true,-1,true)
			if distance%5==0 and game.view==1:
				var offset: Vector2 = [Vector2(-39,72),Vector2(-5,116),Vector2(32,160)][int(distance/5)-1]
				var label := _screen(p)+offset
				draw_line(_screen(p),label,Color("fff8c7a8"),1.6,true)
				_panel(Rect2(label-Vector2(27,15),Vector2(54,30)),INK,4)
				_txt(label+Vector2(0,6),"%d m"%distance,16,GOLD,true)
		previous = p
		if z==D.FRONT:
			break
const K = preload("res://art/kit.gd")
const D = preload("res://field/dimensions.gd")
const Players = preload("res://actors/lineup.gd")
const INK := Color("0b2634ed")
const CLOUD := Color("f8f7eb")
const FOAM := Color("a1d9cc")
const GOLD := Color("ffcc6d")
const AQUA := Color("087675")
const MUTED := Color("245164")
var game
var hits := {}
var preview_recording := false
var _font := K.face()

func action_at(point: Vector2) -> String:
	for s in hits:
		if hits[s].has_point(point):
			return s
	return ""

func _txt(p: Vector2, t: String, fs := 21, color := CLOUD, center := false) -> void:
	if center:
		p.x -= _font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*.5
	draw_string(_font,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)

func _panel(rect: Rect2, fill: Color, radius := 8) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.bg_color = fill
	draw_style_box(style,rect)

func _draw() -> void:
	if not game:
		return
	hits.clear()
	var edge := size * .05
	var a: Vector2 = edge
	var b: Vector2 = size-edge
	var rigs: Players = game.lineup
	if game.view < 2:
		_zone()
	if game.view == 2 or game.measuring:
		_measures()
	_track_ball()
	_panel(Rect2(a,Vector2(329,63)),INK)
	var center := a + Vector2(37,31)
	var diamond := PackedVector2Array([center+Vector2(0,-19),center+Vector2(19,0),center+Vector2(0,19),center+Vector2(-19,0),center+Vector2(0,-19)])
	draw_polyline(diamond,FOAM,2.8,true)
	draw_circle(center,5,GOLD,true,-1,true)
	_txt(a+Vector2(72,41),"青汐高中",26)
	draw_line(a+Vector2(197,17),a+Vector2(197,46),MUTED,2)
	_txt(a+Vector2(218,40),"投捕练习",21,FOAM)
	var tabs := Vector2(b.x-446,a.y)
	_panel(Rect2(tabs,Vector2(446,63)),INK)
	for i in 4:
		var pos := tabs+Vector2(6+109*i,6)
		var region := Rect2(pos,Vector2(107,51))
		hits["cam%d"%(i+1)] = region
		var current: bool = i==game.view
		if current or region.has_point(get_local_mouse_position()):
			_panel(region,AQUA if current else MUTED,5)
		_txt(pos+Vector2(14,33),str(i+1),19,GOLD if current else FOAM)
		_txt(pos+Vector2(40,33),["打者","投手","全场","本垒"][i],21)
	if game.measuring or game.recorder:
		var p := Vector2(a.x,a.y+74)
		_panel(Rect2(p,Vector2(329,90)),INK)
		var metrics := "120 Hz     %.1f ms    %s" % [game.frame_ms,"记录中" if game.recorder else "F8 记录"]
		if preview_recording:
			metrics = "120 Hz     /     四分之一速复看"
		_txt(p+Vector2(17,34),metrics,19,FOAM)
		_txt(p+Vector2(17,69),"出手 %.2f m    过板 %.1f ms"%[rigs.release_point.y,1000*rigs.flight.plate_time],19)
	if (game.measuring or (not game.running and game.tick>0 and not preview_recording)) and game.view!=2:
		_timeline(Vector2(size.x*.5,a.y+30))
	_buttons(b)
	if game.view != 2:
		var right := Vector2(b.x-251,b.y-73)
		_panel(Rect2(right,Vector2(251,73)),INK)
		_txt(right+Vector2(19,29),"四缝线直球",19,FOAM)
		_txt(right+Vector2(19,56),rigs.phase,19,GOLD)
		_txt(right+Vector2(134,50),"140",35)
		_txt(right+Vector2(202,49),"km/h",14,FOAM)
	else:
		_panel(Rect2(Vector2(b.x-251,b.y-58),Vector2(251,58)),INK)
		_txt(b-Vector2(232,23),"拖动旋转   /   滚轮缩放",19)

func _buttons(b: Vector2) -> void:
	var base := Vector2(size.x*.5-298,b.y-58)
	_panel(Rect2(base,Vector2(740,58)),INK)
	var keys := [["pitch","空格","投球",151],["pause","P","暂停" if game.running else "播放",121],
		["slow","L","慢放",121],["ruler","M","标尺",121],["reset","R","复位",120],["hud","H","隐藏",104]]
	var x := 9
	for item in keys:
		var p := base+Vector2(x,6)
		var rect := Rect2(p,Vector2(item[3]-5,46))
		hits[item[0]] = rect
		var on: bool = (item[0]=="ruler" and game.measuring) or (item[0]=="slow" and game.slow)
		var width := 58 if x==9 else 31
		if rect.has_point(get_local_mouse_position()):
			_panel(rect,MUTED,4)
		_panel(Rect2(p+Vector2(8,7),Vector2(width,32)),GOLD if on or x==9 else MUTED,5)
		_txt(p+Vector2(8+width*.5,30),item[1],17,INK if on or x==9 else CLOUD,true)
		_txt(p+Vector2(17+width,30),item[2],20,GOLD if on else CLOUD)
		x += item[3]

func _timeline(center: Vector2) -> void:
	var rigs: Players = game.lineup
	var p := center-Vector2(370,19)
	_panel(Rect2(p,Vector2(740,43)),INK)
	var stamp := int(roundf((rigs.time-Players.RELEASE)*1000.0))
	_txt(p+Vector2(16,29),"离手 %+d ms"%stamp,17,FOAM)
	var start := p+Vector2(172,22)
	draw_line(start,start+Vector2(363,0),MUTED,5)
	for sec in [Players.RELEASE,Players.RELEASE+rigs.flight.plate_time]:
		var q := start+Vector2(363*sec/2.8,0)
		draw_line(q-Vector2(0,7),q+Vector2(0,7),CLOUD,2)
	draw_circle(start+Vector2(363*rigs.time/2.8,0),7,GOLD,true,-1,true)
	_txt(p+Vector2(561,29),"←  → 逐帧   "+("¼×" if game.slow else "1×"),17)

