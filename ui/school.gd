## P6b/P6c. One desk for the current season, three-year archive and file slots.
extends "res://ui/club.gd"
const HEADS := {"club_files":"生涯存档","club_file_confirm":"存档确认","club_annals":"青汐校史",
	"club_old_game":"往届战报","club_old_player":"毕业生档案","club_mail":"部室队务","club_pitch_log":"最后的配球",
	"club_memories":"三年纪念册","club_photo":"搭档合照",
	"club_people":"人物册","club_honors":"青汐荣誉墙","club_pencil":"白石的暗号本","club_scouting":"球探手册"}
const STAMPS := {"spring":"春招","plan":"训练安排","play":"赛前","report":"赛后","autumn":"补招","closed":"毕业"}
const RUST := Color("c46143")

func _desk_title(title: String) -> String:
	if data.year==3 and screen_name=="club_closed": return "三个夏天"
	return HEADS.get(screen_name,title)

func _desk() -> void:
	super()
	if screen_name in ["club_home","club_closed","club_before","club_recruit"]:
		_action_row(game.DESK_TABS,918,966,861,60)
	else:
		_txt(Vector2(1580,1011),"生涯进度     /     %02d    ·    72"%yr.day(),21,SUB,true)

func _draw_page() -> void:
	super()
	match screen_name:
		"club_files","club_file_confirm": _files()
		"club_memories","club_photo": _scrapbook()
		"club_mail","club_pitch_log": _letters()
		"club_annals": _annals()
		"club_old_game": _receipt()
		"club_old_player": _alumnus()

func _files() -> void:
	if screen_name=="club_file_confirm":
		_panel(Rect2(150,236,1627,555),PAPER,13)
		_ink(210,366,("读取" if game.load_mode else "替换")+"手动档 %d？"%game.slot_no,49,CLAY)
		var details: Dictionary = game.slots[game.slot_no-1]
		_ink(210,471,"手动档    "+_stamp(details),29,PEN,1471)
		_ink(210,544,"当前进度    "+Year.year_name(data.year)+"    "+Year.TIMES[data.turn-1]+"    "+STAMPS[data.phase],28,SEA,1498)
		_ink(210,683,"读取后将用这份进度替换自动档。其他手动档保留。" if game.load_mode else "原有手动进度会被替换。需要保留时，请选择其他位置。",27,CLAY,1480)
		_row(843,400)
		return
	_choice("file_mode",Vector2(150,228),447,68,focus_id=="file_mode")
	_ink(644,274,"自动档     /     "+Year.year_name(data.year)+"      "+Year.TIMES[data.turn-1]+"      "+STAMPS[data.phase]+"       ·       生涯 %02d / 72"%yr.day(),27,MINT,1126)
	for i in 3:
		var button := "slot"+str(i+1)
		var info: Dictionary = game.slots[i]
		var y := 329+i*152
		var box := Rect2(150,y,1627,133)
		hits[button] = box
		var on := focus_id==button
		_panel(box,SUN if on else PAPER if info.occupied else DEEP,9)
		var tint := PEN if on or info.occupied else PALE
		_txt(Vector2(200,y+79),"%02d"%(i+1),42,SEA if on or info.occupied else MINT)
		_ink(335,y+58,_stamp(info) if info.occupied else "存档受保护" if info.protected else "空白手动档",32,tint,1118)
		var message := "在这里保存当前校队" if not game.load_mode else "还没有保存记录"
		if info.occupied: message = "存档时间    "+info.saved.replace("T","  ")+"   UTC"
		if info.warning!="": message = info.warning
		_ink(335,y+105,message,21,CLAY if info.occupied or on else SUB,1105)
		_ink(1545,y+78,"已保护" if info.protected else "读取" if game.load_mode else "写入",29,tint,184)
	_ink(153,818,"左右切换保存和读取。比赛中途离开会回到赛前，已有战报直接恢复到赛后。",22,SUB,1613)
	_action_row(["start_over","back"],516,848,888)

func _stamp(info: Dictionary) -> String:
	return "%s      %s      %s         %d 人在队      正式赛 %d 胜"%[Year.year_name(info.year),Year.TIMES[info.turn-1],STAMPS[info.phase],info.count,info.wins]

func _finish_name(book: Dictionary) -> String:
	if book.national==4: return "全国冠军"
	if book.defeat: return Year.STAGES[book.defeat]+"止步"
	return "晋级全国" if book.regional==3 else "参赛中" if book.wins else "备战中"

func _summary() -> void:
	if data.year<3:
		super()
		return
	_panel(Rect2(613,229,1164,684),PAPER,12)
	_ink(654,310,"青汐高中    /    第 72 回合",29,SEA)
	_ink(650,392,"三届毕业生，三个夏天",51,PEN,1085)
	var gains := 0
	var gifts := 0
	var alumni := 0
	for i in 3:
		var book := yr.season(i+1)
		var y := 492+i*83
		gains += book.training_gain
		gifts += book.partners.size()
		alumni += book.archives.size()
		draw_line(Vector2(656,y-52),Vector2(1738,y-52),LINEN,2)
		_txt(Vector2(656,y),Year.year_name(i+1),26,SEA)
		_ink(890,y,_finish_name(book),30,PEN,397)
		_ink(1310,y,"%d 胜     %d 安打     成长 +%d"%[book.wins,book.hits,book.training_gain],22,PEN,422)
	_ink(659,749,"培养    全队提升 %d 点      /      传承    %d 人毕业，%d 人接棒"%[gains,alumni,gifts],27,CLAY,1055)
	_ink(659,846,"打开三年纪念册，或去校史重看曾经的打席。",23,SEA,1058)

func _annals() -> void:
	for i in 3:
		var x := 150+i*548
		var on: bool = i+1==game.viewed_year
		_panel(Rect2(x,235,530,289),PAPER if on else DEEP,10)
		_panel(Rect2(x,235,530,10),SUN if on else SEA,5)
		_txt(Vector2(x+35,308),Year.year_name(i+1),29,SEA if on else MINT)
		if i>=data.year:
			_txt(Vector2(x+35,413),"尚未到来",30,SUB)
			continue
		hits["summer_"+str(i+1)] = Rect2(x,235,530,289)
		var b := yr.season(i+1)
		var tint := PEN if on else PALE
		_ink(x+35,395,_finish_name(b),41,tint,455)
		_ink(x+35,462,"正式赛 %d 胜     成长 +%d     毕业 %d 人"%[b.wins,b.training_gain,b.archives.size()],24,tint,458)
	var current := yr.season(game.viewed_year)
	_panel(Rect2(150,549,1627,253),DEEP,9)
	_ink(186,613,"年度目标    "+Year.GOALS[current.goal]+"             第一支安打    "+("未记录" if current.first_hit=="" else current.first_hit),26,MINT,1510)
	if current.games.size():
		var g: Dictionary = game.past_game()
		_ink(186,679,"战报    %d / %d       %s    青汐 %d – %d %s       %d 局"%[game.game_index+1,current.games.size(),g.title,g.score[1],g.score[0],g.opponent,g.lines.size()],26,PALE,1530)
	_ink(186,749,"陈列柜    "+("    ".join(current.cabinet) if current.cabinet.size() else "暂无纪念物"),22,SUN,1540)
	_row(842,253)

func _alumnus() -> void:
	var info: Dictionary = game.past_student()
	var book := yr.season(game.viewed_year)
	_panel(Rect2(150,236,1627,549),PAPER,10)
	_ink(202,308,"青汐高中     /     "+Year.year_name(book.year)+"毕业生",25,SEA)
	_ink(202,400,"#%02d     %s"%( [info.number,info.name] ),52,PEN,924)
	_ink(202,480,info.gift+"     /     "+("交给 "+yr.player(info.to).name if info.to else "留在陈列柜"),30,CLAY,1467)
	var last: Dictionary = info.last
	var line := "没有出场记录"
	if last.size(): line = "%s    %s    对 %s     %d – %d"%[Year.year_name(last.year),Year.STAGES[last.turn],last.opponent,last.score[1],last.score[0]]
	_ink(202,571,"最后一场     "+line,26,PEN,1460)
	_ink(202,665,"参与过的收藏球    %d        搭档合照    %d"%[info.clips.size(),yr.photo_friends(info.id).size()],25,SEA,1460)
	if info.clips.size(): _ink(202,733,_moment(info.clips[game.clip_index]),23,PEN,1466)
	if _rain_photo(info.id): _shelter(Vector2(1190,301),.76)
	_row(842,386)

func _letters() -> void:
	var row: Dictionary = game.note()
	if row.is_empty():
		_panel(Rect2(150,242,1626,549),DEEP,10)
		_ink(233,485,"部室的信箱还是空的。",40,MINT)
		_ink(233,572,"在同一组训练或一起参加正式比赛后，队友之间会有新的约定。",25,PALE,1420)
	elif screen_name=="club_pitch_log":
		var pitches: Array = yr.find_game(row.game).last_pitches
		if pitches.size()<3: pitches = pitches.slice(0,1)
		for i in pitches.size():
			var entry: Dictionary = pitches[i]
			var x := 148+i*549
			_panel(Rect2(x,241,529,543),PAPER,10)
			_ink(x+32,308,"第 %d 球    /    %s"%[entry.pitch,entry.pitcher],27,SEA,469)
			_strike_chart(Vector2(x+265,488),entry.pos)
			_ink(x+32,676,Pitch.LABELS[entry.kind]+"    "+CALL.get(entry.call,entry.call),28,PEN,462)
			var repeated: bool = i>0 and entry.id==pitches[i-1].id and entry.kind==pitches[i-1].kind
			_ink(x+32,737,"连续同球种，留意对方预判" if repeated else "打者    "+entry.batter,21,CLAY if repeated else SEA,457)
	else:
		var long_form := yr.long_story(game.note_index)
		var pages: Array = data.events
		_panel(Rect2(150,235,495,566),DEEP,10)
		_ink(182,302,"队务    /    %d 封未读"%game.unread_count(),26,MINT,405)
		var begin: int = floori(game.note_index/6.)*6
		for i in mini(6,pages.size()-begin):
			var e: Dictionary = pages[begin+i]
			var y := 333+i*72
			var focus: bool = begin+i==game.note_index
			var box := Rect2(166,y,462,60)
			hits["letter_"+str(begin+i)] = box
			if focus: _panel(box,SUN,7)
			elif not game.pad and box.has_point(get_local_mouse_position()): _panel(box,SEA,7)
			draw_circle(Vector2(193,y+30),6,CLAY if e.id not in data.read_index else SEA)
			_ink(217,y+40,e.title,22,PEN if focus else PALE,389)
		_panel(Rect2(667,235,1111,566),PAPER,10)
		_ink(712,309,"%s    /    %s     ·     %s"%[Year.year_name(row.year),Year.TIMES[(row.day-1)%24],"队务短笺" if not long_form else "部室留声"],23,SEA,993)
		_ink(709,396,row.title,44,PEN,1005)
		draw_line(Vector2(710,429),Vector2(1727,429),LINEN,2)
		_ink(711,498,row.text if long_form else row.note,27,PEN,1004)
		var key_id := yr.pair_key(row)
		if row.code=="battery" and long_form:
			var log := yr.find_game(row.game)
			if log.get("last_pitches",[]).size():
				var pitch: Dictionary = log.last_pitches.back()
				_strike_chart(Vector2(1510,643),pitch.pos,.77)
				_ink(719,605,"末球   %s  对  %s"%( [pitch.pitcher,pitch.batter] ),25,SEA,586)
				_ink(719,683,"回到这一球练习，原有赛果保持不变。",22,CLAY,595)
		elif row.has("actor"):
			_ink(713,630,"在人物册查看这封信。"+("现在还可以回信。" if yr.can_answer(row) else "你的回信已保存。" if row.reply>=0 else "当时的短笺已归档。"),25,SEA,968)
		elif key_id!="":
			var target: Dictionary = data.targets[key_id]
			var desc := "可以选择一次共同目标。" if yr.can_promise(row) else "这次没有约定共同目标。"
			if target.kind>=0: desc = Year.PAIR_GOALS[target.kind]+("     已完成" if target.done else "     已约定")
			_ink(713,661,desc,28,CLAY,963)
		else:
			_ink(711,663,_names(row.players.slice(0,6),"青汐高中"),26,SEA,979)
		_ink(713,752,"已读" if row.id in data.read_index else "未读",21,CLAY,322)
	_row(842,minf(377,1528./game.items().size()))

func _strike_chart(center: Vector2, point: Vector3, scale_factor := 1.) -> void:
	var zoom := 283.*scale_factor
	var size_zone := Vector2(Match.F.WIDTH,Match.F.HIGH-Match.F.LOW)*zoom
	var origin := center-size_zone*.5
	draw_rect(Rect2(origin,size_zone),SEA,false,3)
	for i in [1,2]:
		var a := origin+Vector2(size_zone.x*i/3.,0)
		var b := origin+Vector2(0,size_zone.y*i/3.)
		draw_line(a,a+Vector2(0,size_zone.y),LINEN,2)
		draw_line(b,b+Vector2(size_zone.x,0),LINEN,2)
	var spot := center+Vector2(point.x,(Match.F.HIGH+Match.F.LOW)*.5-point.y)*zoom
	draw_circle(spot,14*scale_factor,PEN)
	draw_circle(spot,10*scale_factor,RUST)

func _scrapbook() -> void:
	var photo := screen_name=="club_photo"
	var entry: Dictionary
	if photo:
		var who: int = game.photo_owner()
		var friend: int = yr.photo_friends(who)[game.page_index]
		entry = {"title":"搭档的合照","caption":"青汐高中     /     棒球部","ids":[who,friend],
			"body":yr.player(who).name+"和"+yr.player(friend).name+"。在训练本里夹了很久的一张照片。"}
	else: entry = yr.memorials()[game.page_index]
	_panel(Rect2(152,230,1625,567),PAPER,12)
	_panel(Rect2(170,230,16,567),RUST,4)
	for i in 7:
		draw_circle(Vector2(208,274+i*79),9,PEN)
		draw_line(Vector2(146,272+i*79),Vector2(208,272+i*79),SUB,5,true)
	_ink(272,320,entry.caption,24,SEA,623)
	_ink(266,447,entry.title,51,PEN,635)
	_ink(271,540,entry.body,27,PEN,697)
	draw_line(Vector2(273,606),Vector2(939,606),LINEN,2)
	_ink(273,713,"青汐高中   /   棒球部" if photo else "三年纪念册      %02d  /  03"%(game.page_index+1),24,CLAY,631)
	_panel(Rect2(997,273,739,481),Color("d4c7a9"),4)
	_panel(Rect2(988,264,739,481),Color("fffdf3"),4)
	_ballpark(Vector2(1011,287),entry.ids)
	var caption := _names(entry.ids,"青汐高中棒球场") if entry.ids.size()<=3 else "青汐高中棒球部    /    %d 人"%entry.ids.size()
	_type(Vector2(1356,717),caption,26,PEN,true,666)
	_row(842,358)

func _ballpark(at: Vector2,ids: Array) -> void:
	draw_set_transform(at)
	draw_rect(Rect2(0,0,693,385),Color("9cd1c7"))
	draw_circle(Vector2(562,97),64,Color("ffe59b"))
	for i in 4:
		var a := Vector2(55+i*167,57+(i%3)*34)
		draw_line(a,a+Vector2(105,0),Color("ffefd3"),6,true)
		draw_line(a+Vector2(30,-8),a+Vector2(72,-8),Color("ffefd3"),9,true)
	for i in 24:
		var h := 22+(i*41)%61
		draw_rect(Rect2(i*29,211-h,26,h),Color("73afa5"))
	for x in [94,596]:
		draw_line(Vector2(x,200),Vector2(x,93),PEN,4)
		draw_rect(Rect2(x-32,78,64,35),PEN)
		for i in 5:
			for j in 2: draw_circle(Vector2(x-23+11*i,88+13*j),4,PAPER)
	draw_rect(Rect2(0,197,693,58),SEA)
	_txt(Vector2(345,233),"Q  I  N  G  X  I",23,PAPER,true)
	draw_rect(Rect2(0,256,693,129),Color("81ad75"))
	draw_colored_polygon(PackedVector2Array([Vector2(72,350),Vector2(346,273),Vector2(622,350),Vector2(520,385),Vector2(163,385)]),Color("cf855b"))
	for k in [-1,1]:
		draw_line(Vector2(347,379),Vector2(347+k*234,286),PAPER,3,true)
	if ids.is_empty():
		_mark(Vector2(346,322),.82)
	else:
		var count := ids.size()
		var per_row := count if count<=7 else ceili(count/2.)
		var spacing := minf(225.,643./per_row)
		var unit := minf(1.,spacing/175.)
		for i in count:
			var second := i>=per_row
			var total := count-per_row if second else per_row
			var x := 346.+((i%per_row)-(total-1)*.5)*spacing
			var y := 381 if second or count<=7 else 265
			draw_set_transform(at+Vector2(x,y),0,Vector2.ONE*unit)
			_portrait_stamp(yr.player(ids[i]))
	draw_set_transform(Vector2.ZERO)

func _portrait_stamp(p: Dictionary) -> void:
	var white: bool = p.get("school",1)==0
	var dye := RUST if white else SEA
	var skin := Color("efb888") if p.id%2 else Color("d99871")
	draw_circle(Vector2(0,-159),58,PEN)
	draw_circle(Vector2(0,-141),55,skin)
	for k in [-1,1]:
		draw_circle(Vector2(k*54,-145),10,skin)
		if p.id%3==0: draw_arc(Vector2(k*21,-140),7,PI,TAU,12,PEN,4,true)
		else: draw_circle(Vector2(k*21,-142),5,PEN)
		draw_line(Vector2(k*29,-130),Vector2(k*39,-130),RUST,4,true)
	draw_arc(Vector2(0,-127),11+p.id%7,.35,PI-.35,14,CLAY,3,true)
	draw_arc(Vector2(0,-186),29,PI,TAU,36,dye,52,true)
	draw_rect(Rect2(-54,-195,108,11),dye)
	_panel(Rect2(-68,-190,136,21),PEN,9)
	if p.main=="C":
		for k in [-1,1]: draw_arc(Vector2(k*21,-142),16,0,TAU,32,PEN,3,true)
		draw_line(Vector2(-5,-142),Vector2(5,-142),PEN,3,true)
	_txt(Vector2(0,-196),"M" if white else "Q",31,PAPER,true)
	_panel(Rect2(-73,-85,146,85),PALE,14)
	_panel(Rect2(-80,-73,24,52),dye,7)
	_panel(Rect2(56,-73,24,52),dye,7)
	_txt(Vector2(0,-53),"白 岬" if white else "青 汐",18,dye,true)
	_txt(Vector2(0,-12),str(p.number),32,PEN,true)

func _rain_photo(uid: int) -> bool:
	if uid!=24: return false
	if yr.chapters(uid).any(func(e): return e.branch=="bench"): return true
	return yr.player(uid).log.all(func(game_log): return game_log.pa==0)

func _gift_card(p: Dictionary) -> void:
	super(p)
	if screen_name=="club_album" and _rain_photo(p.id):
		_shelter(Vector2(1361,351),.62)

# A photo from the dugout for a graduating player who waited for a pinch-hit opportunity.
func _shelter(at: Vector2, factor: float) -> void:
	var unit := Vector2.ONE*factor
	draw_set_transform(at,0,unit)
	_panel(Rect2(6,7,600,410),Color("cabb9f"),5)
	_panel(Rect2(0,0,600,410),Color("fffdf4"),5)
	draw_rect(Rect2(20,20,560,310),Color("96bcc1"))
	draw_rect(Rect2(20,178,560,93),Color("578782"))
	draw_rect(Rect2(20,268,560,62),Color("b17d5a"))
	for i in 52:
		var drop := Vector2(42+(i*171)%526,67+(i*111)%199)
		draw_line(drop,drop+Vector2(-9,24),Color("b9dddd"),3,true)
	for x in [57,516]:
		draw_rect(Rect2(x,20,18,310),PEN)
		draw_line(Vector2(x+9,123),Vector2(x+99 if x<100 else x-81,33),PEN,14,true)
	draw_rect(Rect2(20,20,560,41),PEN)
	draw_line(Vector2(20,60),Vector2(580,60),SEA,7)
	draw_set_transform(at+Vector2(446,329)*factor,0,unit*.82)
	_portrait_stamp(yr.player(11))
	draw_set_transform(at+Vector2(182,330)*factor,0,unit)
	_portrait_stamp(yr.player(24))
	draw_set_transform(at,0,unit)
	var wood := Color("f4bc72")
	draw_line(Vector2(254,303),Vector2(382,235),CLAY,18,true)
	draw_line(Vector2(254,303),Vector2(382,235),wood,12,true)
	draw_line(Vector2(331,262),Vector2(382,235),wood,28,true)
	draw_circle(Vector2(382,235),14,wood)
	draw_line(Vector2(249,294),Vector2(260,314),wood,7,true)
	draw_line(Vector2(244,286),Vector2(306,278),SEA,21,true)
	draw_colored_polygon(PackedVector2Array([Vector2(278,267),Vector2(325,248),Vector2(351,306),Vector2(305,320)]),SUN)
	draw_line(Vector2(304,309),Vector2(346,295),RUST,5,true)
	draw_circle(Vector2(293,276),15,Color("d99871"))
	_txt(Vector2(300,381),"雨棚下，宫泽替学弟擦干球棒。",28,PEN,true)
	draw_set_transform(Vector2.ZERO)
