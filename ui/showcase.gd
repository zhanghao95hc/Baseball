## P5. All interaction targets use the same 1920 x 1080 viewport as P4.
extends "res://ui/batting_review.gd"
const Cases = Match.Situations
const Skills = Match.Talents
var scrub := Rect2(244,787,1432,48)

func _draw_page() -> void:
	match screen_name:
		"traits": _traits()
		"challenges": _challenges()
		"stage_end": _stage_end()
		"derby","board": _competition()
		"derby_ball": _distance()
		"derby_end": _round_end()
		"cut": _cut_in()
		"replay": _replay()
		_:
			super()
			if screen_name=="pitch_result" and q.tape:
				_btn(Vector2(mid+220,bottom-332),256,55,"watch",game.key_name("watch",game.pad)+"    回放本球",false,22)

func _book(title: String, caption: String) -> void:
	_shade()
	_panel(Rect2(96,74,1728,877),Color("082735f5"),18)
	_mark(Vector2(184,165),.86)
	_txt(Vector2(260,187),title,56)
	_txt(Vector2(803,179),caption,25,MINT)
	draw_line(Vector2(151,246),Vector2(1768,246),SEA,2)
	_footer()

func _challenges() -> void:
	var selected: int = mini(4,game.cursor)
	var tally := 0
	for i in 5:
		if game.records.cleared(i): tally+=1
	_book("逆转挑战","青汐高中     /     已通过    %d   ·   5"%tally)
	_list(Vector2(158,303),502,79,16,true)
	for i in 5:
		if game.records.cleared(i): _diamond(Vector2(605,342+95*i),12,SEA if selected==i else MINT,5)
	var p := Vector2(748,305)
	_slug(p,"打击" if selected not in [2,3] else "投球",140)
	_txt(p+Vector2(183,30),"青汐高中棒球场     /     "+game.LIGHTS[Cases.WEATHER[selected]],22,SUB)
	_type(p+Vector2(0,135),Cases.TITLES[selected],54,PALE)
	_type(p+Vector2(0,211),Cases.SCENES[selected],29,MINT,false,960)
	_panel(Rect2(p+Vector2(0,270),Vector2(975,114)),DEEP)
	_type(p+Vector2(30,338),Cases.LINES[selected],26,PALE,false,913)
	_type(p+Vector2(0,469),Cases.GOALS[selected],30,SUN,false,963)
	var record: Dictionary = game.records.progress.get(str(selected),{})
	var status := "尚未通过    /    可按相同局面反复练习"
	if game.records.cleared(selected):
		status = "首次通过   %s      最少   %d 球      已见   %d 种结果"%[record.first.left(10),record.fewest,record.branches.size()]
	_type(p+Vector2(0,545),status,22,SUB,false,963)

func _stage_end() -> void:
	var result := q.result
	var ok: bool = result["pass"]
	_book("挑战通过" if ok else "再试一次","第 %02d 题       /       %s"%[q.chapter+1,Cases.TITLES[q.chapter]])
	_type(Vector2(mid,365),result.reason,37,SUN if ok else ORANGE,true,1410)
	_final_score()
	_type(Vector2(mid,637),Cases.GOALS[q.chapter],27,MINT,true,1450)
	_type(Vector2(mid,705),"共 %d 球     ·     %s     ·     %s"%[result.pitches,_explain()[0],"终场" if result.ended else "目标判定结束"],24,SUB,true,1460)
	_row(796,247,78)

func _final_score() -> void:
	_txt(Vector2(mid,544),"%d   –   %d"%s.score,112,PALE,true)
	for i in 2:
		_type(Vector2(mid-440+i*880,519),s.teams[i],42,PALE,true,364)

func _competition() -> void:
	var board: int = game.division
	var rows: Array = game.records.boards[board]
	_book("全垒打大赛","本地排名      /      "+("辅助组" if board else "标准组")+"      /      晴天下午    无风")
	_list(Vector2(158,302),520,78,15)
	var notes := ["十颗好球，球出区自动重投。","看球、挥空、界外都算一次机会。","先比全垒打数，再比最远距离和总距离。","按平地首次落点计算，界外不累计。"]
	notes.append("辅助组开放集中与横向修正。" if board else "标准组关闭集中与横向修正。")
	for i in notes.size():
		_type(Vector2(159,717+i*43),notes[i],22,MINT if i==4 else SUB,false,534)
	var p := Vector2(754,300)
	_panel(Rect2(p,Vector2(1005,589)),DEEP)
	var xs := [102,353,599,851]
	for i in 4:
		_txt(p+Vector2(xs[i],62),["名次","全垒打","最远","总距离"][i],24,MINT,true)
	_rule(p+Vector2(39,94),927)
	if rows.is_empty():
		_type(p+Vector2(502,295),"打完十球，在这里留下第一条成绩",26,PALE,true,864)
	for i in mini(7,rows.size()):
		var entry: Dictionary = rows[i]
		var cols := [str(game.records.rank(entry,board)),str(entry.homers),"%.2f m"%(entry.best*.001),"%.2f m"%(entry.total*.001)]
		for j in 4: _txt(p+Vector2(xs[j],153+i*64),cols[j],27,GOLD if not i else PALE,true)

func _live_keys() -> void:
	if q.derby: return
	if q.batting and play.steal_play:
		_tag(Vector2(mid,bottom-75),s.players[play.thief].name+"    正在盗二垒",GOLD,25)
		return
	super()

func _explain() -> Array:
	if play.steal_play and q.ruling.status=="committed":
		var who: String = s.players[play.thief].name
		var caught := false
		for out in q.ruling.outs:
			if out.id==play.thief: caught = true
		return [("盗垒被抓" if caught else "盗垒成功")+"    ·    "+str(CALL.get(q.ruling.call,"")),who+(" 到垒前被触杀" if caught else " 抢先触到二垒")]
	return super()

func _score() -> void:
	if not q.derby:
		super()
		return
	_panel(Rect2(left,Vector2(433,164)),DARK)
	_txt(left+Vector2(24,42),"全垒打    %d       第 %d / 10 球"%[q.bombs,mini(10,q.distances.size()+int(not q.resolved))],25,GOLD)
	for i in 10:
		draw_circle(left+Vector2(34+i*40,83),10,MINT if i<q.distances.size() else MUTED,true,-1,true)
	_txt(left+Vector2(24,135),"%s组     最远  %.2f m"%[game.value("division"),q.best],24)

func _distance() -> void:
	_field_screen()
	hits.clear()
	var p := Vector2(mid-505,bottom-268)
	_panel(Rect2(p,Vector2(1010,268)),DARK)
	var desc := "机器失投    自动重投" if q.invalid_delivery else "全垒打" if q.ruling.call=="home_run" else "界外" if q.ruling.call=="foul" else "未越墙" if q.swing.hit else "未挥棒" if q.swing.mode==Swing.TAKE else "挥空"
	_type(p+Vector2(32,71),desc,38,SUN,false,580)
	_txt(p+Vector2(730,71),"%.2f m"%q.last_distance,35,PALE)
	_type(p+Vector2(32,130),"已打 %d 球     ·     %d 支全垒打     ·     累计 %.2f m"%[q.distances.size(),q.bombs,q.total],24,MINT,false,912)
	_btn(p+Vector2(32,171),945,66,"step_ball",key("Enter","A")+"     "+("查看成绩" if q.distances.size()==10 else "下一球"),true,25)

func _round_end() -> void:
	_book("十球成绩","本地排名     /     "+game.value("division")+"组")
	_type(Vector2(mid,380),"第 %d 名"%game.derby_rank,47,SUN,true)
	_txt(Vector2(mid,549),"%d    /    10"%q.bombs,107,PALE,true)
	_type(Vector2(mid,638),"全垒打",28,MINT,true)
	_type(Vector2(mid,723),"最远   %.2f m         总距离   %.2f m"%[q.best,q.total],30,PALE,true)
	_row(802,391,74)

func _cut_in() -> void:
	var time: float = game.cut_time
	var which: String = game.cut_key
	var who: String = {"summer":"宫泽","guard":"风间","hero":"夏野","ace":"黑崎","last":"林川"}[which]
	var dx := 110.*(1.-smoothstep(0,.18,time))
	draw_rect(Rect2(Vector2.ZERO,size),Color("06172661"))
	var p := Vector2(-dx,307)
	draw_colored_polygon(PackedVector2Array([p,p+Vector2(1170,0),p+Vector2(964,430),p+Vector2(0,430)]),Color("072331ee"))
	draw_line(p+Vector2(0,430),p+Vector2(964,430),SUN,6)
	draw_line(p+Vector2(978,430),p+Vector2(1184,0),MINT,6)
	_slug(p+Vector2(175,60),who+"    /    觉醒",244)
	_txt(p+Vector2(165,257),Skills.NAMES[which],126,SUN)
	_type(p+Vector2(174,356),Skills.HELP[which],32,PALE,false,765)
	_btn(Vector2(right.x-262,bottom-82),262,70,"skip_cut",key("Enter","A")+"    跳过",false,24)

func _pitch_values() -> Dictionary:
	var values := super()
	var boost := q.pitch_effects(q.power)
	values.vmax += boost.get("speed",0.)
	values.radius = boost.get("radius",1.)
	if boost.get("fresh",false): values.effective = 1.
	return values

func _axis_multiplier() -> float:
	return q.swing_effects(Swing.NORMAL).get("axes",1.)

func _field_screen() -> void:
	super()
	if screen_name!="" or not q.features: return
	if q.prompt!="" and not q.batting and not q.auto_field:
		_btn(Vector2(left.x,left.y+197),365,68,"jump",game.key_name("jump",game.pad)+("     跳接" if q.prompt=="jump" else "     飞扑"),false,28,true)
	if not waiting: return
	_btn(left+Vector2(0,183),265,60,"traits",game.key_name("traits",game.pad)+"    特长说明",false,22)
	if q.chapter>=0:
		var target: String = Cases.GOALS[q.chapter]
		if q.chapter==3: target += "   ·   剩 %d 球"%(3-s.version)
		_tag(Vector2(mid,left.y+27),target,SUN,22)
	var line := q.talents.describe(s,q.brain.memory)
	if line!="":
		_tag(Vector2(mid,left.y+90),line,MINT,18)
	var open := q.talents.options(s,q.player_side)
	for i in open.size():
		var action: String = open[i]
		var at := Vector2(right.x-416,bottom-316-i*82)
		_btn(at,416,71,"skill_"+action,game.key_name(["awake","alternate"][i],game.pad)+"    觉醒  ·  "+Skills.NAMES[action],false,23,true)
	if q.batting and q.can_steal():
		_btn(Vector2(left.x,bottom-316),348,71,"steal",game.key_name("steal",game.pad)+("     取消盗垒" if q.stealing else "     起跑盗二垒"),q.stealing,23)

func _replay() -> void:
	var tape: Match.Tape = game.tape
	var t: float = game.playhead
	var b: Node3D = game.cards[game.clip_team].ball
	if b.visible and not game.camera.is_position_behind(b.global_position):
		var point := _screen(b.global_position)
		draw_arc(point,11,0,TAU,32,NIGHT,4,true)
		draw_arc(point,12,0,TAU,32,SUN,1.8,true)
	_panel(Rect2(left,Vector2(543,111)),DARK)
	_txt(left+Vector2(23,48),("精彩回放    /    "+tape.highlight) if tape.highlight!="" else "本球回放",31,SUN)
	_txt(left+Vector2(23,89),"%s    对    %s         %s"%[tape.pitcher.name,tape.row.name,Pitch.LABELS[tape.pitch.kind]],23,PALE)
	_tag(Vector2(right.x-125,left.y+31),key("Esc","B")+"    返回原局面",PALE,23)
	_panel(Rect2(187,751,1546,253),DARK,13)
	var a := Vector2(scrub.position.x,scrub.get_center().y)
	var width := scrub.size.x
	var frac: float = (t-game.clip_start)/(game.clip_end-game.clip_start)
	draw_line(a,a+Vector2(width,0),MUTED,7)
	draw_line(a,a+Vector2(width*frac,0),MINT,7)
	for event in [0.,tape.action_time,tape.finish_time]:
		if event>=game.clip_start and event<=game.clip_end:
			var p := a+Vector2(width*inverse_lerp(game.clip_start,game.clip_end,event),0)
			draw_line(p-Vector2(0,11),p+Vector2(0,11),PALE,2)
	draw_circle(a+Vector2(width*frac,0),12,SUN,true,-1,true)
	_row(855,226,64)
	_txt(Vector2(244,968),key("拖动时间线或用 ← → 微调    ↑ ↓ 选择    Enter 确认","左摇杆拖动    ↑ ↓ 选择    A 确认"),21,SUB)
	_txt(Vector2(1420,968),"%.2f   /   %.2f s"%[t-game.clip_start,game.clip_end-game.clip_start],24,MINT)

func _traits() -> void:
	_book("特长与觉醒","每队每场只能觉醒一次      /      同类效果取较强一项")
	var passive := [
		["林川    满垒控球","满垒时，出手误差圈缩小 16%"],
		["夏野    逆风长打","本队落后时，强挥越接近棒芯，球速加成越高"],
		["白石    读暗号","对手连续两次投同种同区的球，提示球种和次数"],
		["风间    追风","首次飞扑额外延伸 0.35 米，扑空仍需起身"],
		["宫泽    板凳上的一棒","代打首个打席，普通棒时机放宽 8 毫秒"],
		["黑崎    玻璃王牌","力度超过 90%，球速上限加 3 km/h，耗力增加 25%"]]
	var active := [["林川    两好","last"],["夏野    末局落后","hero"],["风间    对方追平分已上垒","guard"],
		["黑崎    体力低于 30%","ace"],["宫泽    毕业年淘汰赛末局","summer"]]
	_slug(Vector2(155,275),"特长    /    自动",238)
	_slug(Vector2(1003,275),"觉醒    /    投球前选择",315)
	for i in passive.size():
		var y := 368+i*95
		_type(Vector2(155,y),passive[i][0],24,SUN,false,738)
		_type(Vector2(155,y+41),passive[i][1],22,SUB,false,745)
		if i>=active.size(): continue
		var action: String = active[i][1]
		_type(Vector2(1003,y),active[i][0]+"    ·    "+Skills.NAMES[action],24,SUN,false,747)
		_type(Vector2(1003,y+41),Skills.HELP[action],22,SUB,false,747)
	_choice("back",Vector2(1003,827),673,72,true)
