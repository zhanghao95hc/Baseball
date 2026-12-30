## E3 / F4. All cards render committed facts or an explicitly labelled preview.
extends "res://ui/school.gd"
const SKILLS = preload("res://simulation/talents.gd")
const BLUE := Color("476487")
const MOSS := Color("45836d")
const FOX := Color("ab5537")

func _draw_page() -> void:
	super()
	match screen_name:
		"club_people": _people()
		"club_pencil": _notebook()
		"club_honors": _honors()
		"club_scouting": _opponents()

func _people() -> void:
	var uid: int = game.actor()
	var entry: Dictionary = game.story_entry()
	for i in 6:
		var other: int = Year.CAST[i]
		var chosen: bool = other==uid
		var y := 232+97*i
		var box := Rect2(150,y,409,86)
		hits["cast_"+str(i)] = box
		var hover: bool = not game.pad and box.has_point(get_local_mouse_position())
		_panel(box,SUN if chosen else SEA if hover else DEEP,9)
		var ink := PEN if chosen else PALE
		var side := SEA if chosen else MINT
		var chapters := yr.chapters(other)
		_txt(Vector2(182,y+54),"%02d"%(i+1),23,side)
		_txt(Vector2(237,y+55),Year.NAMES[other],30,ink)
		var status := "等候来信" if chapters.is_empty() else "%d 封"%chapters.size()
		if yr.answered(other): status = "已回信"
		elif chapters.any(func(e): return yr.can_answer(e)): status = "可回信"
		_ink(403,y+53,status,21,side,131)
	_panel(Rect2(582,232,1195,571),PAPER,11)
	var accent := FOX if uid==6 else SEA
	_panel(Rect2(582,232,1195,10),accent,5)
	var p: Dictionary = Year.Rivals.report(0,1).rows[5] if uid==6 else yr.player(uid)
	var retired: bool = data.year>2 if uid==6 else uid not in data.members
	var team := "白岬工业" if uid==6 else "青汐高中"
	var state_line := "毕业档案" if retired and uid not in data.seniors else "已退队" if retired else Year.role_name(p.main)
	_ink(626,312,team+"     /     "+state_line,23,accent,347)
	_ink(625,405,Year.NAMES[uid],55,PEN)
	_ink(769,401,"#%02d"%p.number,28,accent)
	_portrait_card(Vector2(630,437),p,uid,accent)
	_ink(624,755,"已回信" if yr.answered(uid) else "人物手记",22,accent,107)
	var power: String = SKILLS.NAMES[Year.GIFTS[uid]] if uid in Year.GIFTS else "读暗号"
	var badge := "已解锁" if yr.answered(uid) else "待解锁"
	if uid==13: badge = "特长"
	_ink(740,755,badge+" · "+power,20,PEN,229)
	draw_line(Vector2(988,275),Vector2(988,753),LINEN,2)
	_ink(1031,313,Year.TITLES[uid],30,accent,690)
	_ink(1031,368,Year.LEADS[uid],23,PEN,699)
	draw_line(Vector2(1030,406),Vector2(1733,406),LINEN,2)
	if entry.is_empty():
		_ink(1031,526,"这一页还没有落笔。",34,PEN)
		_ink(1031,604,"与白岬交手后，回这里看看。" if uid==6 else "完成比赛后，可以在这里读到他的信。",24,accent)
	else:
		var stamp := "%s   %s"%[Year.year_name(entry.year),Year.TIMES[(entry.day-1)%24]]
		var date_label: String = stamp+"    /    "+entry.title.get_slice("·",1).strip_edges()
		_ink(1031,463,date_label,23,CLAY,699)
		_ink(1031,522,entry.note,24,accent,699)
		var open := yr.can_answer(entry)
		if open or entry.reply>=0 or entry.branch=="cover":
			_ink(1031,586,entry.text,26,PEN,699)
		else:
			_ink(1031,586,"回信期已过，这张短笺留在册里。",24,PEN,699)
		_panel(Rect2(1028,632,699,128),Color("e5e5cb"),8)
		if entry.reply>=0:
			var which: int = 2*entry.reply
			_ink(1055,678,"你的回信     /     "+Year.dialogue(entry)[which],23,accent,648)
			_ink(1055,729,Year.dialogue(entry)[which+1],25,PEN,644)
		elif open:
			_ink(1055,683,"选一句话回给"+Year.NAMES[uid]+"。",25,PEN,639)
			var tip := "首次回信解锁「"+power+"」，下场起生效。" if uid!=13 and not yr.answered(uid) else "回信会保存在本次生涯里。"
			_ink(1055,729,tip+"    期限  "+Year.TIMES[(entry.until-1)%24],21,accent,638)
		else:
			_ink(1055,708,"封存于青汐高中棒球部    /    "+stamp,24,accent,652)
	_row(842,minf(370,1540./game.items().size()))

func _portrait_card(at: Vector2, p: Dictionary, uid: int, ink: Color) -> void:
	_panel(Rect2(at+Vector2(5,7),Vector2(313,259)),Color("d1c19e"),6)
	_panel(Rect2(at,Vector2(313,259)),Color("fffdf5"),6)
	draw_set_transform(at)
	draw_rect(Rect2(11,11,291,237),Color("efb688") if uid==6 else Color("a8d2c6"))
	draw_circle(Vector2(242,67),33,Color("ffefbd"))
	for i in 11:
		var h := 13+(37*i)%41
		draw_rect(Rect2(11+27*i,171-h,21,h),Color("c88061") if uid==6 else Color("6ba697"))
	draw_rect(Rect2(11,163,291,85),ink)
	draw_set_transform(at+Vector2(157,248),0,Vector2(.92,.92))
	_portrait_stamp(p)
	draw_set_transform(at)
	if uid==19:
		_mark(Vector2(73,183),.66)
	elif uid in [14,24]:
		draw_line(Vector2(224,224),Vector2(259,110),Color("e7aa67"),13,true)
		draw_line(Vector2(245,155),Vector2(259,110),Color("ffca82"),23,true)
		draw_circle(Vector2(259,110),11,Color("ffca82"))
	elif uid==13:
		_panel(Rect2(37,164,58,72),BLUE,4)
		_panel(Rect2(46,176,40,15),PAPER,2)
		draw_line(Vector2(45,165),Vector2(45,235),PEN,3)
	elif uid==11:
		draw_rect(Rect2(215,179,67,45),PAPER)
		draw_polyline(PackedVector2Array([Vector2(215,179),Vector2(249,205),Vector2(282,179)]),CLAY,3,true)
	else:
		_txt(Vector2(251,216),"151",23,PAPER,true)
	draw_set_transform(Vector2.ZERO)

func _notebook() -> void:
	var dots := yr.pencil_marks()
	_panel(Rect2(154,238,1621,557),PAPER,10)
	draw_line(Vector2(930,243),Vector2(930,789),Color("d4c5a6"),8)
	for i in 9:
		var y := 274+i*60
		draw_circle(Vector2(900,y),6,PEN)
		draw_circle(Vector2(959,y),6,PEN)
		draw_line(Vector2(900,y),Vector2(959,y),SUB,4,true)
	var book := yr.season(1)
	_ink(197,310,"引诱球    /    白石的原笔记",31,PEN)
	for i in dots.size():
		var dot: Dictionary = dots[i]
		var x := 375+343*i
		_type(Vector2(x,392),"%s   ·   第 %d 球"%[dot.opponent,dot.pitch],24,SEA,true,310)
		var center := Vector2(x,541)
		_strike_chart(center,dot.pos,.95)
		var where := center+Vector2(dot.pos.x,(Match.F.HIGH+Match.F.LOW)*.5-dot.pos.y)*(283.*.95)
		draw_arc(where,23+i,0.,TAU-.15,32,BLUE,2,true)
		draw_arc(where+Vector2(-3,1),24+i,.3,TAU,33,BLUE,1.5,true)
		_type(Vector2(x,707),Pitch.LABELS[dot.kind]+("  ·  放过" if dot.take else "  ·  出棒"),23,BLUE,true,316)
	_ink(199,763,"红点是实际过板位置。只记录已投出的球。",21,SEA,654)
	for i in 7:
		var y := 389+55*i
		draw_line(Vector2(1029,y),Vector2(1710,y),LINEN,2)
	_ink(1040,316,"这页留给谁",38,PEN)
	_ink(1041,383,"「先看手腕，再看手指。",27,BLUE)
	_ink(1070,438,"如果我握了两次拳，就照你自己的意思投。」",26,BLUE,640)
	var hand: Dictionary = book.partners.get(13,{})
	var words := "九月退队后，在学长传承里选接棒人。"
	if hand.size():
		words = "白石    →    "+yr.player(hand.to).name+"      /      "+Year.ARTICLE[hand.type]
	elif book.archives.size(): words = "暗号本留在陈列柜。"
	_ink(1040,601,words,29,CLAY,650)
	_ink(1040,705,"原笔迹随暗号本保留。" if hand.get("type")==3 else "传承专项选「捕手研判」可交出这本笔记。",23,SEA,652)
	_row(842,380)

func _honors() -> void:
	for i in 3:
		var x := 150+i*548
		var on: bool = i+1==game.viewed_year
		var ink := PEN if on else PALE
		var tone := SEA if on else MINT
		_panel(Rect2(x,233,530,571),PAPER if on else DEEP,10)
		_panel(Rect2(x,233,530,10),SUN if on else SEA,5)
		_txt(Vector2(x+39,308),Year.year_name(i+1),29,tone)
		if i>=data.year:
			_txt(Vector2(x+39,542),"尚未到来",29,SUB)
			continue
		var book := yr.season(i+1)
		var crown: bool = book.national==4
		var regional: bool = book.regional==3
		var cloth := CLAY if crown else SEA if regional else BLUE
		var p := Vector2(x+405,240)
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(85,0),p+Vector2(85,140),p+Vector2(42,121),p+Vector2(0,140)]),cloth)
		_mark(p+Vector2(42,61),.71)
		_ink(x+39,406,_finish_name(book),41,ink,438)
		_ink(x+39,486,"地区决赛    胜    "+book.schedule[9] if regional else "地区赛    %d 胜"%book.regional,24,tone,436)
		_ink(x+39,555,"全国决赛    胜    "+book.schedule[14] if crown else "全国赛    %d 胜"%book.national if regional else "全国赛    未晋级" if book.defeat else "全国赛    待定",24,tone,434)
		draw_line(Vector2(x+40,602),Vector2(x+492,602),LINEN if on else SEA,2)
		_ink(x+39,661,"首安    "+(book.first_hit if book.first_hit!="" else "未记录"),23,ink,435)
		_ink(x+39,730,"传承 %d 份    /    收藏 %d 球    /    成长 +%d"%[book.partners.size(),book.yearbook.size(),book.training_gain],22,ink,442)
	_row(842,386)

func _opponents() -> void:
	var team: Dictionary = game.dossier
	var local: bool = team.rival<7
	var accent := MOSS if local else BLUE
	var selected: Dictionary = team.rows[game.visitor_index]
	_panel(Rect2(150,234,986,570),DEEP,10)
	_txt(Vector2(176,293),team.school,32,PALE)
	var division := "地区赛    %02d / 07"%(team.rival+1) if local else "全国赛    %02d / 15"%(team.rival-6)
	_ink(690,290,Year.year_name(team.year)+"     ·     "+division,23,MINT,426)
	var columns := [209,333,461,598,725,825,925,1025]
	var titles := ["棒次","姓名","守位","投打","击球","力量","选球","速度"]
	for i in titles.size(): _txt(Vector2(columns[i],351),titles[i],21,SUB,true)
	for i in 9:
		var p: Dictionary = team.rows[i]
		var box := Rect2(169,368+47*i,946,42)
		var focus: bool = i==game.visitor_index
		hits["visitor_"+str(i)] = box
		if focus: _panel(box,SUN,5)
		elif not game.pad and box.has_point(get_local_mouse_position()): _panel(box,SEA,5)
		elif i%2==0: _panel(box,Color("163d49"),5)
		var cells := [str(i+1),p.name,Year.role_name(p.position),("左" if p.throw_left else "右")+" / "+("左" if p.left else "右"),str(p.contact),str(p.power),str(p.eye),str(p.speed)]
		for j in cells.size():
			var color := PEN if focus else MINT if j==0 or (j>=4 and int(cells[j])>=75) else PALE
			_type(Vector2(columns[j],box.position.y+29),cells[j],23,color,true,128)
	_panel(Rect2(1155,234,622,570),PAPER,10)
	_panel(Rect2(1155,234,622,11),accent,5)
	_ink(1190,303,"#%02d    %s     /     %d 年级"%[selected.number,Year.role_name(selected.main),selected.grade],23,accent)
	_ink(1189,378,selected.name,47,PEN,282)
	_ink(1490,368,("左投" if selected.throw_left else "右投")+"    "+("左打" if selected.left else "右打"),26,accent,257)
	_ink(1191,447,"守备 %d       臂力 %d       耐力 %d"%[selected.field,selected.arm,selected.endurance],25,PEN,552)
	_ink(1191,504,"控球 %d       变化 %d"%[selected.control,selected.spin],25,PEN,552)
	var extra := "副守位    "+("  /  ".join(selected.sub) if selected.sub.size() else "无")
	if selected.main=="P": extra = "%d km/h     "%selected.vmax+_pitches(selected.pitches)
	_ink(1191,562,extra,24,CLAY,555)
	draw_line(Vector2(1190,611),Vector2(1738,611),LINEN,2)
	_ink(1191,673,"当场先发" if game.frozen_lineup else "球探笔记",25,accent)
	_ink(1191,729,team.note,24,PEN,549)
	if team.conserve: _ink(1191,776,"黑崎上次体力耗尽，留意前段配球。",21,CLAY,545)
	_row(842,375)
