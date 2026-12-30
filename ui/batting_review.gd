## C6 / G1. One scorebook, two levels of detail. The compact card is only
## visible before a delivery. The full explorer opens after a quick game.
extends "res://ui/game.gd"

func _draw_page() -> void:
	if screen_name!="bat_review":
		super()
		return
	var model: BatInfo = game.bat_review
	var row := model.current()
	var team := model.side
	_shade()
	_panel(Rect2(96,66,1728,904),NIGHT,19)
	_mark(Vector2(178,141),.84)
	_txt(Vector2(236,161),"打击复盘",51)
	_slug(Vector2(498,122),s.teams[team]+"    ·    "+("我方" if team==q.player_side else "对手"),217)
	_type(Vector2(1028,154),"本队第 %d 球    /    共 %d 球"%[model.selection[team]+1,model.rows[team].size()],23,MINT,false,343)
	_txt(Vector2(1584,157),"%s    %d  –  %d    %s"%[s.teams[0],s.score[0],s.score[1],s.teams[1]],32,PALE,true)
	_metrics(model.summary[team])
	_pitch_list(model)
	_zone_chart(model,row)
	_pitch_detail(row)
	_row(859,193,72)
	_txt(Vector2(100,1019),key("← →  逐球浏览      ↑ ↓  选操作      Enter  确认      Esc  返回      可点击左侧球列","十字键左右  逐球浏览      上下  选操作      A  确认      B  返回"),21,PALE)

func _metrics(stats: Dictionary) -> void:
	_panel(Rect2(138,204,1644,99),DEEP,10)
	var cols := [["打席",stats.pa],["打率",stats.average],["安打 / 打数","%d / %d"%[stats.hits,stats.ab]],
		["触球 / 出棒","%d / %d"%[stats.contact,stats.offered] if stats.offered else "—"],["追打 / 区外球","%d / %d"%[stats.chase,stats.outside] if stats.outside else "—"],
		["仰角 ≥ 35°",stats.high]]
	for i in cols.size():
		var x := 275+274*i
		if i: draw_line(Vector2(x-137,225),Vector2(x-137,282),SEA,2)
		_txt(Vector2(x,238),cols[i][0],21,MINT,true)
		_txt(Vector2(x,284),str(cols[i][1]),34,PALE,true)

func _pitch_list(model: BatInfo) -> void:
	var list: Array = model.rows[model.side]
	var selected: int = model.selection[model.side]
	var first := clampi(selected-3,0,maxi(0,list.size()-7))
	_txt(Vector2(151,364),"全场球号",26,MINT)
	_txt(Vector2(354,362),"球种",21,SUB)
	_txt(Vector2(506,362),"打击结果",21,SUB)
	for i in range(first,mini(first+7,list.size())):
		var e: Dictionary = list[i].entry
		var y := 390+60*(i-first)
		var rect := Rect2(138,y,510,54)
		hits["pitch_row_"+str(i)] = rect
		var active := i==selected
		var fg := NIGHT if active else PALE
		var muted := DEEP if active else SUB
		var hovered: bool = not game.pad and rect.has_point(get_local_mouse_position())
		_panel(rect,SUN if active else SEA if hovered else DEEP,6)
		_txt(Vector2(158,y+36),"%02d"%e.pitch,23,fg)
		_txt(Vector2(218,y+36),"%d%s"%[e.before.inning,"上" if e.side==0 else "下"],21,muted)
		_type(Vector2(300,y+36),Pitch.LABELS[e.kind],21,fg,false,152)
		_type(Vector2(484,y+36),BatInfo.outcome(e,CALL.get(e.call,e.call)),21,fg,false,148)

func _zone_chart(model: BatInfo, row: Dictionary) -> void:
	var list: Array = model.rows[model.side]
	var first: int = row.first
	var selected: int = model.selection[model.side]
	var points := []
	var zoom := 407.0
	for i in range(first,list.size()):
		if list[i].first!=first: break
		var pos: Vector3 = list[i].entry.location
		points.append(pos)
		zoom = minf(zoom,minf(185./(absf(pos.x)+D.RADIUS),165./(absf(pos.y-.8)+D.RADIUS)))
	var c := Vector2(889,563-.05*zoom)
	_txt(Vector2(889,365),"本打席过板点    %d / %d"%[selected-first+1,points.size()],24,MINT,true)
	_plate_map(c,zoom)
	for i in points.size():
		if i+first==selected: continue
		var at := _dot(c,points[i],zoom,1)
		draw_circle(at,14,PALE,true,-1,true)
		_txt(at+Vector2(0,6),str(i+1),17,NIGHT,true)
	var pick := _dot(c,row.entry.location,zoom,1)
	draw_circle(pick,19,NIGHT,true,-1,true)
	draw_circle(pick,16,SUN,true,-1,true)
	_txt(pick+Vector2(0,7),str(selected-first+1),19,NIGHT,true)
	_txt(Vector2(889,768),"好球区内" if row.inside else "好球区外",24,SUN,true)
	_txt(Vector2(889,805),"打者视角    ·    右侧是一垒",19,SUB,true)

func _pitch_detail(row: Dictionary) -> void:
	var w: Swing = row.swing
	var e: Dictionary = row.entry
	var a: Dictionary = e.before
	_panel(Rect2(1130,330,652,484),DEEP,12)
	_type(Vector2(1161,388),"%s  对  %s"%[e.pitcher_name,e.batter_name],30,PALE,false,402)
	_slug(Vector2(1590,353),BatInfo.outcome(e,CALL.get(e.call,e.call)),161)
	_type(Vector2(1162,439),"投前   %d – %d     %d 坏  %d 好    %d 出局     本球得 %d 分"%[a.score[0],a.score[1],a.balls,a.strikes,a.outs,e.scorers.size()],21,MINT,false,592)
	_rule(Vector2(1161,468),590)
	_type(Vector2(1161,517),"%s    %.1f km/h      %s    %s"%[Pitch.LABELS[e.kind],e.speed*3.6,BatInfo.ACTION[e.action],BatInfo.timing(w)],24,PALE,false,590)
	if w.mode==Swing.TAKE:
		_type(Vector2(1161,575),"过板高度  %.1f cm     距中线  %.1f cm"%[e.location.y*100,absf(e.location.x)*100],23,PALE,false,590)
		_txt(Vector2(1161,633),"看球没有挥棒时差和出射数据",22,SUB)
	else:
		_type(Vector2(1161,575),"球心相对准星    横向 %s    竖向 %s"%[_offset_cm(w.diff.x),_offset_cm(w.diff.y)],22,PALE,false,590)
		if w.hit:
			var quality := "短打" if w.mode==Swing.BUNT else ("棒芯" if w.barrel() else "质量")+" %.0f%%"%(w.quality*100)
			_type(Vector2(1161,633),"%s     初速 %.1f m/s     仰角 %.1f°"%[quality,w.exit_speed,w.elevation],23,SUN,false,590)
		else:
			_txt(Vector2(1161,633),"挥空    ·    没有击球初速和仰角",22,SUB)
	_rule(Vector2(1161,671),590)
	var why := BatInfo.out_note(e)
	_type(Vector2(1161,719),why if why!="" else "再练这一球",22,MINT,false,592)
	_type(Vector2(1161,775),BatInfo.advice(row),24,PALE,false,592)

func _offset_cm(cm: float) -> String:
	return "0.0 cm" if absf(cm)<.05 else "%+.1f cm"%cm

func _field_screen() -> void:
	super()
	if screen_name!="" or q.state!=Drill.READY or not q.batting or q.exercise or game.plate_card.is_empty():
		return
	var p := left+Vector2(0,264)
	_panel(Rect2(p,Vector2(456,67+game.plate_card.size()*40)),DARK,10)
	_txt(p+Vector2(19,36),"本打席    ·    最近来球",22,MINT)
	_txt(p+Vector2(348,36),game.key_name("book",game.pad)+"  记分簿",17,SUB,true)
	for i in game.plate_card.size():
		var e: Dictionary = game.plate_card[i]
		var at := p+Vector2(19,79+i*40)
		_type(at,Pitch.LABELS[e.kind],19,PALE,false,110)
		_txt(at+Vector2(120,0),"%.0f km/h"%(e.speed*3.6),18,SUB)
		_txt(at+Vector2(230,0),BatInfo.ACTION[e.action],19,PALE)
		_type(at+Vector2(306,0),CALL.get(e.call,e.call),19,SUN,false,124)

func _verdict() -> void:
	super()
	if screen_name!="practice_result" or game.mode_name!="rehearse" or game.last_mode!="bat_review" or not game.bat_review:
		return
	var row: Dictionary = game.bat_review.current()
	var p := Vector2(left.x,bottom-258)
	_panel(Rect2(p,Vector2(365,258)),NIGHT,12)
	_txt(p+Vector2(20,40),"第 %d 球    ·    对照"%row.entry.pitch,22,SUN)
	for i in 2:
		var w: Swing = row.swing if i==0 else q.swing
		var y := 86+92*i
		var color := PALE if i==0 else MINT
		_txt(p+Vector2(20,y),"原球" if i==0 else "这次",21,color)
		var act: String = BatInfo.ACTION[Match.Feed.ACTIONS[w.mode]]
		_type(p+Vector2(97,y),act+"    "+BatInfo.timing(w),21,color,false,245)
		var contact := "挥空"
		if w.mode==Swing.TAKE:
			var inside: bool = row.inside if i==0 else BatInfo.Zone.contains(q.pitch.actual)
			contact = "好球区内" if inside else "好球区外"
		if w.hit:
			contact = "初速 %.1f m/s    仰角 %.1f°"%[w.exit_speed,w.elevation]
		_type(p+Vector2(20,y+38),contact,20,SUB,false,325)
		if i==0: _rule(p+Vector2(20,y+56),325)
