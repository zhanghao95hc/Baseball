## F6. Route, cards and score slips. Only reads the selected expedition.
extends "res://ui/stories.gd"
const Tour = preload("res://expedition/run.gd")
const PITCHES = preload("res://simulation/pitch.gd")
const HEADINGS := {"tour_captains":"选择队长","tour_ready":"赛前整备","tour_reward":"过关奖励","tour_book":"征程图鉴",
	"tour_result":"征程结算","tour_error":"保存中断","club_auto":"比赛实况","club_break":"暂停模拟","club_line":"先发与守位"}
const TEAL := Color("186959")
const TICKET := Color("133d50")
const STRIPE := Color("386271")
const CARD_COLORS := [TEAL,FOX,BLUE]
var run: Tour

func _draw_page() -> void:
	if not game.traveling:
		run = null
		super()
		return
	run = game.tour
	if not screen_name.begins_with("tour_"):
		super()
		return
	var ids: Array = game.items()
	focus_id = ids[game.cursor] if game.cursor in range(ids.size()) else ""
	_desk()
	match screen_name:
		"tour_captains": _captains()
		"tour_ready": _departure()
		"tour_reward": _rewards()
		"tour_result": _results()
		"tour_book": _museum()
		"tour_error":
			_ink(197,442,"征程还在本次游戏里，暂时无法写入磁盘。",40,PALE,1510)
			_ink(197,536,"检查可用空间和写入权限后重试，奖励只结算一次。",25,MINT,1480)
			_action_row(ids,662,821,598)

func _desk() -> void:
	if not game.traveling:
		super()
		return
	_shade()
	_panel(Rect2(96,54,1728,899),Color("072432fa"),19)
	_panel(Rect2(96,54,15,899),SUN,7)
	_mark(Vector2(180,131),.91)
	_txt(Vector2(243,108),"青 汐     /     五 站 随 机 征 程",20,MINT)
	var title: String = HEADINGS[screen_name]
	if screen_name=="club_line" and game.fixture: title = "临场换人"
	_txt(Vector2(240,170),title,50)
	var active := run!=null and screen_name!="tour_captains"
	draw_line(Vector2(798,115),Vector2(1650,115),STRIPE,4)
	for i in 5:
		var x := 798+i*213
		var past: bool = active and i<run.d.games.size()
		var current: bool = active and i+1==run.d.turn and not past
		var fill := (SEA if run.d.games[i].won else FOX) if past else SUN if current else TICKET
		if past and i: draw_line(Vector2(x-213,115),Vector2(x,115),SEA,5)
		draw_colored_polygon(PackedVector2Array([Vector2(x,83),Vector2(x+32,115),Vector2(x,147),Vector2(x-32,115)]),fill)
		_txt(Vector2(x,123),str(i+1),21,NIGHT if current else PALE,true)
		var tag: String = Tour.ROUTE[i]
		if past:
			var g: Dictionary = run.d.games[i]
			tag = "%s    %d–%d"%[Year.SCHOOLS[g.rival],g.score[1],g.score[0]]
		_txt(Vector2(x,175),tag,22,SUN if current else MINT if past else SUB,true)
	_rule(Vector2(150,202),1626)
	_footer()
	_txt(Vector2(1560,1010),"本轮种子     %d"%run.d.seed if active else "三局淘汰制     /     五站决胜",21,SUB,true)

func _card(id: String, at: Vector2, height: int, ink: Color, on := false) -> void:
	var box := Rect2(at,Vector2(521,height))
	hits[id] = box
	_panel(box,SUN if focus_id==id else MINT if on else STRIPE,14)
	_panel(box.grow(-5),PAPER,11)
	_panel(Rect2(at+Vector2(5,5),Vector2(511,65)),ink,9)
	for i in 23:
		draw_line(at+Vector2(21+i*21,height-69),at+Vector2(32+i*21,height-69),Color("bcbb9e"),2)
	for x in [4,517]: draw_circle(at+Vector2(x,height-69),10,NIGHT)

func _condition_label() -> String:
	return "体力" if game.traveling else super()

func _condition_value(p: Dictionary) -> String:
	if not game.traveling: return super(p)
	if not run.d.energy.has(p.id): return "—"
	var energy: float = game.fixture.rest[p.id] if game.fixture else run.d.energy[p.id]
	return "%d%%"%roundi(100.*energy/Year.stamina(p))

func _captains() -> void:
	_ink(152,256,"队长带队，按空缺补齐九名先发和三名替补。全队至少两名投手，赛后恢复体力上限的 40%。",24,PALE,1575)
	for i in 3:
		var uid: int = Tour.CAPTAINS[i]
		var p: Dictionary = game.preview_captains.player(uid)
		var x := 150+i*553
		var ink: Color = CARD_COLORS[i]
		var id := "captain_"+str(uid)
		_card(id,Vector2(x,290),517,ink)
		_txt(Vector2(x+29,337),"0%d      /      %s     %s"%[i+1,Year.role_name(p.main),p.name],29)
		_txt(Vector2(x+391,335),"#%02d"%p.number,23,PALE,true)
		_portrait_card(Vector2(x+32,388),p,uid,ink)
		var stats := [["球速","控球","耐力"],["力量","选球","击球"],["速度","击球","守备"]]
		var values := [[p.vmax,p.control,p.endurance],[p.power,p.eye,p.contact],[p.speed,p.contact,p.field]]
		for j in 3:
			_txt(Vector2(x+428,415+85*j),stats[i][j],20,ink,true)
			_txt(Vector2(x+428,454+85*j),str(values[i][j]),33,PEN,true)
		_ink(x+34,702,Tour.MOTTO[i],24,PEN,451)
		_txt(Vector2(x+34,779),"觉醒    "+SKILLS.NAMES[Year.GIFTS[uid]],22,ink)
		_txt(Vector2(x+424,779),"选他  ›",23,CLAY,true)
	_ink(153,884,"每轮单独组队。仅继承图鉴与历届成绩，校队生涯不受影响。",24,MINT,1153)
	_action_row(["tour_back"],1463,843,314)

func _departure() -> void:
	var team := run.d
	_panel(Rect2(150,234,719,567),PAPER,11)
	_ink(186,298,"青汐    /    "+run.player(team.captain).name+" 队",36,PEN,355)
	_ink(629,294,"九人先发  ·  三名候补",21,TEAL,212)
	draw_line(Vector2(185,326),Vector2(838,326),LINEN,2)
	for i in 9:
		var p := run.player(team.order[i])
		var y := 371+42*i
		var x := 184
		_txt(Vector2(x,y),"%02d"%(i+1),20,CLAY)
		_txt(Vector2(x+51,y),p.name,24,PEN)
		_txt(Vector2(x+168,y),Year.role_name(team.roles[i]),21,TEAL)
		_txt(Vector2(x+261,y),"击球 %d      力量 %d      速度 %d"%[p.contact,p.power,p.speed],21,PEN)
		if p.id==team.captain: _txt(Vector2(x+604,y),"队长",20,CLAY)
	draw_line(Vector2(185,731),Vector2(838,731),LINEN,2)
	_ink(184,774,"候补      "+_team_names(run.bench()),22,TEAL,639)
	var options_here := run.choices()
	var selected := run.scout_report(team.turn)
	_ink(907,272,run.event(),29,SUN,440)
	_ink(1348,272,"选一支对手，按确认切换" if options_here.size()>1 else "三局淘汰   ·   同分打延长",23,MINT,426)
	for i in options_here.size():
		var info := run.opposition(options_here[i],1)
		var key := "route_"+str(i)
		var wide := options_here.size()==1
		var box := Rect2(904+443*i,302,873 if wide else 430,134)
		var chosen: bool = i==team.pick
		if not wide: hits[key] = box
		_panel(box,MINT if chosen else TICKET,10)
		if focus_id==key: draw_rect(box.grow(-2),SUN,false,5,true)
		var fg := PEN if chosen else PALE
		_txt(box.position+Vector2(23,54),info.school,32,fg)
		_txt(box.position+Vector2(box.size.x-85,50),Tour.style(info),23,fg,true)
		_ink(box.position.x+24,box.position.y+105,"%s投  %s    %d km/h"%["左" if info.left else "右",info.pitcher,info.vmax],22,fg,290)
		if not wide and chosen: _txt(box.position+Vector2(363,105),"已选",19,fg,true)
	_ink(909,485,selected.note,25,PALE,860)
	if team.video.has(run.rival()):
		_distribution(team.video[run.rival()],Vector2(908,534),862)
	else:
		_ink(909,537,"球种      "+_pitches(selected.pitches),24,MINT,855)
		_ink(909,581,"延长每半局从二垒有人、零出局开始。",22,SUB,852)
	_rule(Vector2(908,614),864)
	_txt(Vector2(909,661),"投手体力     /     赛后恢复上限的 40%",23,MINT)
	var index := 0
	for uid in team.energy:
		var p := run.player(uid)
		var at := Vector2(908+436*(index%2),706+67*floori(index/2.))
		_txt(at,p.name,24)
		_panel(Rect2(at+Vector2(79,-18),Vector2(182,14)),STRIPE,5)
		var top := Year.stamina(p)
		var pct: float = team.energy[uid]/top
		if pct>.01: _panel(Rect2(at+Vector2(79,-18),Vector2(182*pct,14)),SUN if pct<.55 else MINT,5)
		_txt(at+Vector2(276,0),"%d / %d"%[roundi(team.energy[uid]),roundi(top)],21,PALE)
		index+=1
	_action_row(["tour_start","scheme","focused","arrange","tour_book","tour_exit"],150,844,1627,68)

func _team_names(ids: Array) -> String:
	var names := PackedStringArray()
	for uid in ids: names.append(run.player(uid).name)
	return "      ".join(names)

func _distribution(film: Dictionary, at: Vector2, span: float) -> void:
	var total := 0
	for n in film.counts: total+=n
	var labels := PackedStringArray()
	var x := at.x
	for kind in 7:
		var amount: int = film.counts[kind]
		if not amount: continue
		var width: float = span*amount/total
		_panel(Rect2(x,at.y+23,maxf(1,width-3),15),[SUN,MINT,Color("93b2e1")][labels.size()%3],3)
		labels.append(PITCHES.LABELS[kind]+" %d%%"%roundi(100.*amount/total))
		x+=width
	_ink(at.x,at.y,film.source+"  %d 球     /     "%total+"     ".join(labels),22,MINT,span)

func _slip() -> void:
	var receipt: Dictionary = run.d.games.back()
	var status := "五战全胜" if receipt.won and run.d.turn==5 else "晋级" if receipt.won else "止步"
	var innings: int = receipt.lines.size()
	_score_card(Year.SCHOOLS[receipt.rival],receipt.score,"%s    ·    %s       /       %s%d 局       /       %d 球"%[run.event(),status,"延长至第 " if innings>3 else "",innings,receipt.total])

func _rewards() -> void:
	_slip()
	_ink(151,446,"选择一项带去下一站",31,PALE)
	_ink(1030,445,"同名奖励最多两次    /    选择后再确认领取",22,MINT,736)
	for i in 3:
		var key: String = run.d.offers[i]
		var x := 150+553*i
		var id := "prize_"+str(i)
		var on: bool = game.candidate==i
		var ink: Color = CARD_COLORS[i]
		_card(id,Vector2(x,475),255,ink,on)
		_txt(Vector2(x+31,520),Tour.PRIZES[key],29)
		_txt(Vector2(x+450,518),"%d / 2"%run.count_of(key),21,PALE,true)
		var caption := ""
		var detail := ""
		match key:
			"relief":
				caption = "换入中继投手  "+run.player(run.reliever()).name
				detail = "替换一名非投手候补，本轮有效。"
			"video":
				caption = "下一站  ·  首发配球分布"
				detail = "查看交手记录或季前模拟练投数据。"
			_:
				caption = "单人    "+Tour.BONUS_NAME[key]+"  +6"
				detail = "持续至本轮结束，受个人上限限制。"
		_ink(x+30,599,caption,29,PEN,463)
		_ink(x+30,639,detail,21,ink,464)
		_ink(x+30,704,"已选择" if on else "选择此项     ›",23,ink,444)
	var buttons := []
	var prompt := "先选一张奖励卡，确认前可以更换。"
	if game.candidate>=0:
		var key: String = run.d.offers[game.candidate]
		if key=="video":
			prompt = "赛前显示历史样本。只在下一站生效，不显示比赛计划。"
		else:
			buttons.append("tour_target")
			var p := run.player(game.award_target)
			if key=="relief":
				var relief := run.player(run.reliever())
				prompt = "换下候补 %s     →     %s    %d km/h     控球 %d    变化 %d"%[p.name,relief.name,relief.vmax,relief.control,relief.spin]
			else:
				var stat: String = Tour.TRAIN[key]
				prompt = "%s     /     %s     %d     →     %d        上限 %d"%[p.name,Tour.BONUS_NAME[key],p[stat],mini(p.cap[stat],p[stat]+6),p.cap[stat]]
		buttons.append("tour_claim")
	buttons.append("tour_exit")
	_ink(152,798,prompt,26,MINT,1572)
	_action_row(buttons,1777-398*buttons.size(),844,398*buttons.size())

func _track(results: Array, at: Vector2) -> void:
	for i in results.size():
		var g: Dictionary = results[i]
		var y := at.y+i*65
		_txt(Vector2(at.x,y),"%02d"%(i+1),22,CLAY)
		_ink(at.x+66,y,Year.SCHOOLS[g.rival],25,PEN,175)
		_txt(Vector2(at.x+276,y),"%d  –  %d"%[g.score[1],g.score[0]],24,PEN,true)
		_txt(Vector2(at.x+401,y),"%d 局"%(g.innings if g.has("innings") else g.lines.size()),21,TEAL)
		_txt(Vector2(at.x+539,y),"胜" if g.won else "负",23,TEAL if g.won else FOX)
		draw_line(Vector2(at.x,y+20),Vector2(at.x+580,y+20),LINEN,1)

func _results() -> void:
	_slip()
	_panel(Rect2(150,417,860,383),DEEP,11)
	_panel(Rect2(1031,417,746,383),PAPER,11)
	var wins: int = run.history.back().wins
	var champion := wins==5
	var at := Vector2(313,575)
	for side in [-1,1]:
		draw_colored_polygon(PackedVector2Array([at+Vector2(side*5,51),at+Vector2(side*68,136),at+Vector2(side*77,96),at+Vector2(side*110,99),at+Vector2(side*58,9)]),FOX)
	draw_circle(at,103,SUN if champion else MINT)
	draw_circle(at,91,TEAL if champion else TICKET)
	_txt(at+Vector2(0,16),str(wins),70,SUN if champion else MINT,true)
	_txt(at+Vector2(0,56),"胜",21,PALE,true)
	_ink(479,522,"五站冠军" if champion else Tour.ROUTE[run.d.turn-1]+"止步",46,SUN,482)
	_ink(480,583,run.player(run.d.captain).name+" 带队     /     "+str(run.d.claims.size())+" 项奖励",24,PALE,467)
	_ink(480,644,"本轮成绩已收录到征程图鉴。",23,MINT,470)
	_ink(193,762,"下一轮重新组队，投手体力与队员能力重置。",24,SUB,745)
	_track(run.d.games,Vector2(1116,476))
	_action_row(game.items(),150,844,1627)

func _museum() -> void:
	var report := run.opposition(game.school_card,1)
	var stats := run.records_for(game.school_card)
	var known: bool = stats.games>0
	var seen := {}
	for g in run.catalogue(): seen[g.rival] = true
	_panel(Rect2(150,234,795,565),DEEP,12)
	_ink(195,302,"对手图鉴      %02d / 22"%seen.size(),25,MINT)
	_ink(196,399,report.school,49,SUN if known else SUB,670)
	if known:
		_ink(195,471,"%s    /    交手 %d 场   ·   %d 胜"%[Tour.style(report),stats.games,stats.wins],26,PALE,691)
		_ink(195,538,report.note,24,MINT,690)
		_ink(195,643,"先发   %s      %d km/h"%[report.pitcher,report.vmax],28,PALE)
		_ink(195,707,_pitches(report.pitches),24,SUB,687)
	else: _ink(195,516,"完成首次交手后收录这支球队的资料。",24,SUB,692)
	_panel(Rect2(965,234,812,565),PAPER,12)
	_ink(1037,308,"历届成绩",31,TEAL)
	if run.history.is_empty():
		_ink(1038,518,"等待第一轮结算",34,PEN)
	else:
		var record: Dictionary = run.history[game.archive_index]
		_ink(1038,378,"队长    %s       /       %d 胜       /       种子 %d"%[Year.NAMES[record.captain],record.wins,record.seed],23,PEN,646)
		_track(record.results,Vector2(1038,478))
	_action_row(game.items(),150,844,1627)
