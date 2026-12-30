## The school desk uses the same action IDs, focus and 5% safe area as the game HUD.
extends "res://ui/showcase.gd"
const Year = preload("res://career/year.gd")
const PAPER := Color("fff4d9")
const PEN := Color("14374a")
const LINEN := Color("d8d6b9")
const CLAY := Color("b3442b")
const TITLES := {"club_home":"校队手记","club_train":"分组训练","club_players":"队员档案",
	"club_hand":"学长传承","club_album":"毕业相册","club_line":"先发与守位","club_calendar":"赛历与战报",
	"club_meeting":"部室交流","club_confirm":"训练确认","club_before":"赛前准备","club_auto":"比赛实况","club_break":"暂停模拟",
	"club_report":"赛后战报","club_closed":"学年总结","club_replace":"重开三年生涯","club_emergency":"紧急补招"}
var yr: Year
var data: Dictionary
var focus_id := ""

func _draw_page() -> void:
	if not screen_name.begins_with("club_"):
		super()
		if screen_name=="" and game.fixture and game.fixture.may_change():
			var hint := "暂停    换人" if game.pad or KEY_L in options.keys.values() else "L    死球换人"
			_btn(left+Vector2(281,183),225,60,"substitute",hint,false,22)
			if game.fixture.reason!="":
				_tag(Vector2(mid,left.y+19),"接管    /    "+game.fixture.reason,SUN,21)
		return
	yr = game.active_team()
	data = yr.d
	var ids: Array = game.items()
	focus_id = ids[game.cursor] if game.cursor in range(ids.size()) else ""
	_desk()
	match screen_name:
		"club_home","club_before","club_closed": _overview()
		"club_recruit","club_train","club_players","club_hand","club_album": _students()
		"club_line": _lineup()
		"club_calendar": _calendar()
		"club_confirm","club_replace","club_emergency","club_meeting": _confirmation()
		"club_auto","club_break": _simcast()
		"club_report": _receipt()

func _desk() -> void:
	var title: String = TITLES.get(screen_name,"春季招新" if data.phase=="spring" else "秋季补招")
	if screen_name=="club_line" and game.fixture: title = "临场换人"
	title = _desk_title(title)
	_shade()
	_panel(Rect2(96,54,1728,899),Color("072432f9"),19)
	_panel(Rect2(96,54,14,899),SEA,6)
	_mark(Vector2(179,131),.85)
	_txt(Vector2(244,106),"青 汐 高 中     /     野 球 部",19,MINT)
	_txt(Vector2(239,169),title,51)
	_txt(Vector2(750,111),Year.year_name(data.year)+"     /     "+Year.SEASONS[yr.period()]+"     /     "+Year.TIMES[data.turn-1],25)
	_txt(Vector2(1691,111),"%02d   /   24"%data.turn,25,SUN,true)
	for i in 24:
		var x := 750+i*43
		var on := i+1==int(data.turn)
		_panel(Rect2(x,133,38,36),SUN if on else SEA if i+1<data.turn else Color("184250"),4)
		_txt(Vector2(x+19,158),str(i+1),19,NIGHT if on else PALE if i+1<=data.turn else SUB,true)
	_rule(Vector2(150,199),1628)
	_footer()

func _desk_title(title: String) -> String:
	return title

func _ink(x: float,y: float,what: String,px := 24,tint := PEN,w := 0.0) -> void:
	_type(Vector2(x,y),what,px,tint,false,w)

func _action_row(ids: Array,x: float,y: float,w: float,h := 64.0) -> void:
	var unit := (w+12)/ids.size()
	for i in ids.size():
		_choice(ids[i],Vector2(x+i*unit,y),unit-12,h,focus_id==ids[i])

func _names(ids: Array,empty := "自由活动") -> String:
	var names := PackedStringArray()
	for uid in ids: names.append(yr.player(uid).name)
	return "  ".join(names) if ids.size() else empty

func _notes(x: int,y: int,w: int,title: String) -> void:
	_panel(Rect2(x,y,w,269),PAPER,10)
	_panel(Rect2(x,y,w,9),SUN,4)
	_ink(x+22,y+51,title,23,SEA,w-44)

func _overview() -> void:
	var closed := screen_name=="club_closed"
	var before := screen_name=="club_before"
	var t := yr.upcoming() if not closed else 0
	_txt(Vector2(150,260),"管理席" if not before else "比赛设置",28,MINT)
	_txt(Vector2(494,260),"%d 人在队"%data.members.size(),21,SUB,true)
	var rows: Array = game.body_items()
	for i in rows.size(): _choice(rows[i],Vector2(149,284+i*70),423,62,rows[i]==focus_id)
	if closed:
		_summary()
		return
	_notes(613,229,354,"下一场  /  "+(Year.STAGES[t] if t else "休赛期"))
	_ink(636,355,("对  "+data.schedule[t]) if t else "毕业在即",51,PEN,312)
	_ink(636,409,("本回合" if t==data.turn else Year.TIMES[t-1]) if t else "整理毕业相册",24,SEA,310)
	_ink(636,462,("九局  ·  单败淘汰" if yr.official(t) else "三局  ·  可平局") if t else "传承在毕业后锁定",22,PEN,309)
	_notes(983,229,387,"本回合  /  "+("训练完成" if before else "三个时段"))
	for i in 3:
		var group: Dictionary = data.training[i]
		var y := 343+57*i
		_txt(Vector2(1008,y),"%02d"%(i+1),20,SEA)
		_ink(1051,y,Year.COURSES[group.type],25,PEN,189)
		_ink(1261,y,"已占用" if group.type==10 else "%d / 6"%group.ids.size(),21,SEA,90)
	_notes(1386,229,391,"毕业名单  /  "+("已退队" if data.seniors.size() else "九月退队"))
	var seniors := yr.seniors()
	_ink(1410,349,_names(seniors.slice(0,3)),29,PEN,339)
	_ink(1410,400,_names(seniors.slice(3,6))+("  等 %d 人"%seniors.size() if seniors.size()>6 else ""),29,PEN,339)
	_ink(1410,462,"已结对 %d 人"%data.partners.size() if data.seniors.size() else "提前培养接棒队员",21,CLAY,340)
	_panel(Rect2(613,521,1164,190),DEEP,10)
	_txt(Vector2(645,571),yr.event(),29,MINT)
	_ink(1012,571,"目标    "+Year.GOALS[data.goal]+("    已达成" if yr.goal_met() else ""),23,SUN,705)
	if before:
		_ink(645,626,"关键打席    得点圈有人、指定球员、再见机会或七局起分差不超过两分时接手",23,PALE,1095)
		_ink(645,675,"模拟中可预约下一打席。暂停后可换人或交还自动，退出比赛回到赛前。",23,SUB,1095)
	else:
		_ink(645,626,"队长   %s        正式登记   %d / 16        正式赛胜场   %d        能力成长   +%d"%[yr.player(data.captain).name,data.registered.size(),data.wins,data.training_gain],24,PALE,1095)
		_ink(645,675,"轮值    "+_names(data.rotation,"待定")+"      ·      先发    "+_names(data.order),22,SUB,1095)
	_panel(Rect2(613,732,1164,181),Color("133644"),10)
	if t and (data.turn in [5,6] or before):
		var report := yr.scout_report(t)
		_txt(Vector2(644,784),"球探报告    /    "+data.schedule[t]+"     ·     "+report.pitcher,26,SUN)
		_ink(644,836,"%s投     %d km/h     %s"%["左" if report.left else "右",report.vmax,_pitches(report.pitches)]+("     上次力竭，留意前段配速" if report.conserve else ""),26,PALE,1093)
		_ink(644,881,"本回合结束后锁定正式名单，请在队员档案调整登记。" if data.turn==6 else "先发投手    "+yr.player(data.order[data.roles.find("P")]).name+"    ·    捕手    "+yr.player(data.order[data.roles.find("C")]).name,22,MINT,1093)
	else:
		_txt(Vector2(644,784),"部 室 留 言",23,SUN)
		var lines: Array = data.turn_gain if before else data.messages
		_ink(644,839,"     ".join(lines.slice(0,3)) if lines.size() else "本回合有比赛，先训练，再上场。" if t==data.turn else "未分组的队员自由活动。每回合结束，全员恢复 12 点疲劳。",24,PALE,1093)
		_ink(644,886,"选好三个时段后，选择「确认本回合」查看预览。" if not data.seniors.size() else "在「学长传承」中选择接棒人，或将纪念物留在陈列柜。",21,SUB,1093)

func _pitches(pitches: Array) -> String:
	var out := PackedStringArray()
	for i in pitches: out.append(Pitch.LABELS[i])
	return "  /  ".join(out)

func _summary() -> void:
	_panel(Rect2(613,229,1164,684),PAPER,12)
	_ink(654,303,"三月下旬    /    毕业仪式",28,SEA)
	_ink(651,397,"青汐高中     "+Year.year_name(data.year),55,PEN,1060)
	var finish: String = "全国冠军" if data.national==4 else Year.STAGES.get(data.defeat,"夏季赛")+"止步"
	var heads := ["战绩","培养","传承"]
	var lines := [finish+"    ·    正式赛 %d 胜    %d 安打"%[data.wins,data.hits],"全队能力提升 %d 点    ·    %d 名在队生升年级"%[data.training_gain,data.members.size()],"%d 人毕业    ·    %d 人接棒    ·    %d 件物品入柜"%[data.seniors.size(),data.partners.size(),data.cabinet.size()]]
	for i in 3:
		var y := 515+101*i
		draw_line(Vector2(657,y-61),Vector2(1731,y-61),LINEN,2)
		_txt(Vector2(657,y),heads[i],26,SEA)
		_ink(806,y,lines[i],30,PEN,910)
	_ink(657,800,"年度目标    "+Year.GOALS[data.goal]+("    已达成" if yr.goal_met() else "    未达成"),25,CLAY,1030)
	_ink(657,862,"第一支正式赛安打    "+(data.first_hit if data.first_hit!="" else "本届未记录"),23,SEA,1050)

func _students() -> void:
	var recruit := screen_name=="club_recruit"
	var training := screen_name=="club_train"
	var gift := screen_name in ["club_hand","club_album"]
	var students: Array = game.members_here()
	var uid: int = game.chosen
	var p := yr.player(uid)
	var y0 := 316 if training else 285
	if training:
		_action_row(["slot","course_type"],150,225,660)
	else:
		_txt(Vector2(152,258),"候选名单" if recruit else "毕业生" if gift else "在队名单",29,MINT)
		_txt(Vector2(482,257),"→   跳到操作区",20,SUB,true)
		_txt(Vector2(770,258),"%d 名"%game._members().size(),23,SUB,true)
	for i in students.size():
		var j: int = students[i]
		var row := yr.player(j)
		var id := "person_"+str(j)
		var box := Rect2(150,y0+i*64,660,56)
		hits[id] = box
		var active := focus_id==id
		var picked: bool = j in data.picked if recruit else j in data.training[game.slot].ids if training else data.partners.has(j) if gift else j in data.registered
		_panel(box,SUN if active else SEA if j==uid else Color("153c49"),6)
		var tint := NIGHT if active else PALE
		var sub := NIGHT if active else MINT
		var baseline := box.position.y+37
		_txt(Vector2(170,baseline),"%02d"%row.number,20,sub)
		_ink(230,baseline,row.name,25,tint,112)
		_txt(Vector2(351,baseline),Year.role_name(row.main),22,tint)
		var text := "疲劳 %02d"%row.fatigue
		if recruit: text = yr.strengths(j)
		elif gift: text = yr.player(data.partners[j].to).name if picked else "陈列柜"
		elif training: text += " → %02d"%yr.preview(j).fatigue
		else: text = "%d 年级    %s"%[row.grade,text]
		_ink(435,baseline,text,20,tint,225)
		var badge := "入选" if recruit else "入组" if training else "接棒" if gift else "登记"
		_ink(697,baseline,("✓ "+badge) if picked else "—",21,sub,102)
	if game._members().size()>8:
		_action_row(["prev_page","next_page"],150,842,447,62)
		_txt(Vector2(697,884),"%d  /  %d"%[game.sheet+1,ceili(game._members().size()/8.)],23,MINT,true)
	_panel(Rect2(842,225,935,592),PAPER,10)
	_ink(878,294,p.name,42,PEN,240)
	var subpos := PackedStringArray()
	for code in p.sub: subpos.append(Year.role_name(code))
	var position := Year.role_name(p.main)+("  /  "+"、".join(subpos) if subpos.size() else "")
	_ink(1105,291,position,24,SEA,333)
	_ink(1460,290,"%s投   %s打    %d 年级"%["左" if p.throw_left else "右","左" if p.left else "右",p.grade],22,PEN,285)
	draw_line(Vector2(879,320),Vector2(1741,320),LINEN,2)
	if gift:
		_gift_card(p)
	elif training:
		_work_card(p)
	else:
		if not recruit or uid in data.seen:
			for i in 9:
				var stat: String = Year.STATS[i]
				var x := 878+289*(i%3)
				var y := 373+57*floori(i/3.)
				_txt(Vector2(x,y),Year.ATTR[i],22,SEA)
				_txt(Vector2(x+78,y),str(p[stat]),27,PEN)
				_txt(Vector2(x+140,y-2),"潜力 %d"%p.cap[stat],18,SEA)
				draw_line(Vector2(x,y+13),Vector2(x+225,y+13),LINEN,4)
				draw_line(Vector2(x,y+13),Vector2(x+2.25*p[stat],y+13),SEA,4)
		else:
			_ink(879,390,"优势    "+yr.strengths(uid),30,PEN,826)
			_ink(879,450,"「"+Year.WISH[p.wish]+"。」",27,SEA,825)
			_ink(879,504,"查看能力可解锁九项数值，已考察  %d / %d"%( [data.seen.size(),4 if data.scouted else 2] ),22,CLAY,860)
		if recruit: _recruit_card(p)
		else: _career_card(p)
	var actions := []
	for id in game.body_items():
		if id not in ["prev_page","next_page","slot","course_type"] and not id.begins_with("person_"): actions.append(id)
	_action_row(actions,842,842,935)

func _recruit_card(p: Dictionary) -> void:
	_ink(879,557,"已选  %d / 6     ·     录取后  %d / 24     ·     选择姓名可勾选或撤回"%[data.picked.size(),data.picked.size()+data.members.size()],22,SEA,853)
	for i in 2:
		var gaps := yr.missing(data.members+data.picked,i==1)
		var x := 877+i*437
		_panel(Rect2(x,583,418,93),Color("ece5c8"),7)
		_txt(Vector2(x+17,618),"当前空缺" if i==0 else "退队后空缺",20,SEA)
		_ink(x+17,656,"、".join(gaps) if gaps.size() else "九个守位均有人选",23,CLAY if gaps.size() else PEN,385)
	_ink(879,727,"已占用第三时段，已考察 %d / 4 人"%data.seen.size() if data.scouted else "可考察两人，追加考察两人需占用第三时段。",23,CLAY,858)
	_ink(879,775,("心愿    "+Year.WISH[p.wish]) if p.id in data.seen else "确认后，春招落选者仍可在秋季补招。",22,PEN,857)

func _career_card(p: Dictionary) -> void:
	var detail := "%d km/h     "%p.vmax+_pitches(p.pitches) if p.main=="P" else "优势    "+yr.strengths(p.id)
	_ink(879,552,detail+"      ·      疲劳 %d    "%p.fatigue+("状态修正 −%d"%Year.tired(p.fatigue) if p.fatigue>=60 else "状态正常"),23,PEN,860)
	_ink(879,610,"出赛  %d 场     /     最近三场"%p.log.size(),22,SEA,851)
	if not p.log.size():
		_ink(879,682,"尚无出场记录",29,PEN)
	for i in mini(p.log.size(),3):
		var entry: Dictionary = p.log[-1-i]
		var where := "代打" if entry.role=="PH" else Year.role_name(entry.role)
		var result := "投 %d 球"%entry.pitches if entry.role=="P" else "%d 打席   %d 安打"%[entry.pa,entry.hits]
		_ink(879,652+i*43,"第%d年  %s    对 %s    %d – %d     %s     %s     经验 +%d"%[entry.year,Year.STAGES[entry.turn],entry.opponent,entry.score[1],entry.score[0],where,result,entry.xp],22,PEN,852)
	_ink(879,790,"正式名单  %d / 16    ·    "%data.registered.size()+("可在六月调整登记" if data.turn<=6 else "本届登记已结束"),21,CLAY,852)

func _work_card(p: Dictionary) -> void:
	var after := yr.preview(p.id)
	var kind: int = data.training[game.slot].type
	for i in 3:
		var group: Dictionary = data.training[i]
		var y := 372+i*57
		var on: bool = game.slot==i
		if on: _panel(Rect2(864,y-36,891,50),Color("f8d88f"),6)
		_ink(879,y,"%02d    %s"%( [i+1,Year.COURSES[group.type]] ),22,PEN,201)
		_ink(1076,y,"已占用" if group.type==10 else "%d / 6"%group.ids.size(),20,SEA,99)
		_ink(1188,y,_names(group.ids,"—"),22,CLAY if p.id in group.ids else SEA,534)
	draw_line(Vector2(879,521),Vector2(1741,521),LINEN,2)
	_ink(879,573,"训练后      疲劳 %d → %d      "%[p.fatigue,after.fatigue]+("击球、守备、控球 −%d"%Year.tired(after.fatigue) if after.fatigue>=60 else "状态正常"),26,PEN,861)
	var selected := kind
	if selected>=9:
		for group in data.training:
			if group.type<9 and p.id in group.ids:
				selected = group.type
				break
	if selected<9:
		var stat: String = Year.STATS[selected]
		var remain := "已达潜力上限" if after[stat]==after.cap[stat] else "还差 %d 经验升级"%(Year.threshold(after[stat])-after.xp[stat])
		_ink(879,634,"%s   %d → %d     经验 %d → %d     %s"%[Year.ATTR[selected],p[stat],after[stat],p.xp[stat],after.xp[stat],remain],27,SEA,858)
	elif kind==9: _ink(879,634,"恢复不占训练次数，可在多个时段休息。",24,SEA,858)
	else: _ink(879,634,"本组已用于追加考察。",24,SEA)
	_ink(879,696,"本组    经验 +%d    疲劳 %+d       已排 %d / 2 次训练"%[Year.XP[kind],Year.LOAD[kind],yr.workload(p.id)],22,CLAY,848)
	_ink(879,762,_work_note(p),21,PEN,855)

func _work_note(p: Dictionary) -> String:
	if not data.bonus.has(p.id): return "选姓名加入或移出。建议分组将重排三组，保留考察时段。"
	var bonus: Dictionary = data.bonus[p.id]
	return "传承    "+yr.player(bonus.from).name+"  /  "+Year.COURSES[bonus.type]+("    本回合兑现 +10 经验" if yr.training_bonus(p.id)>=0 else "    本学年首次训练 +10 经验")

func _gift_card(p: Dictionary) -> void:
	var kind := yr.handover(p.id)
	var done := screen_name=="club_album"
	_ink(879,402,Year.ARTICLE[kind],39,PEN,846)
	_ink(879,469,"「"+Year.NOTES[kind]+"」",29,SEA,844)
	var who: int = data.partners.get(p.id,{}).get("to",0)
	var words: String = yr.player(who).name+"    /    "+Year.COURSES[kind]+("    下年度首训 +10 经验" if data.year<3 else "    赠言留在相册") if who else "物件留在队史陈列柜"
	_ink(879,539,words,24,CLAY,850)
	if p.log.size():
		var last: Dictionary = p.log.back()
		_ink(879,613,"最后一场    %s    对 %s    %d – %d"%[Year.STAGES[last.turn],last.opponent,last.score[1],last.score[0]],25,PEN,850)
	else: _ink(879,613,"这一年没有出赛",25,PEN)
	if done:
		var entry: Dictionary = data.archives[data.seniors.find(p.id)]
		_ink(879,687,"参与的收藏片段    %d 球"%entry.clips.size(),25,SEA)
		if entry.clips.size(): _ink(879,755,_moment(entry.clips[posmod(game.clip_index,entry.clips.size())]),23,PEN,852)
	else:
		_ink(879,684,"共同训练两次或共同正式出赛一次，可选一名后辈。",23,SEA,850)
		_ink(879,754,"符合条件    "+_names(yr.mentor_choices(p.id).slice(1),"尚无合适人选"),23,PEN,850)

func _lineup() -> void:
	var draft: Array = game.draft
	var roles: Array = game.positions
	var index: int = game.line_index
	var live: bool = game.fixture!=null
	var intro := "选中棒次，再选队友交换守位或选候补替换。换下后本场不能再上。" if live else "先选一个棒次，再选另一棒交换，或选候补换人。副位守备 −6，非适任 −18。"
	_ink(151,254,intro,23,SUB,1618)
	_panel(Rect2(149,287,548,527),Color("114c4c"),10)
	_txt(Vector2(423,331),"守 备 位 置",22,MINT,true)
	var home := Vector2(423,711)
	var coords := {"P":Vector2(423,599),"C":Vector2(423,748),"1B":Vector2(584,598),
		"2B":Vector2(500,510),"3B":Vector2(259,598),"SS":Vector2(347,510),
		"LF":Vector2(246,428),"CF":Vector2(423,389),"RF":Vector2(599,428)}
	draw_arc(home,358,PI*1.25,PI*1.75,50,SEA,5,true)
	for h in [-1,1]:
		draw_line(home,home+Vector2(238*h,-265),MINT,2,true)
		draw_line(home+Vector2(119*h,-132),home+Vector2(0,-264),MINT,2,true)
	draw_colored_polygon(PackedVector2Array([home,home+Vector2(-117,-132),home+Vector2(0,-262),home+Vector2(117,-132)]),Color("de956d92"))
	for i in 9:
		var role: String = roles[i]
		var p := yr.player(draft[i])
		var pos: Vector2 = coords[role]
		_panel(Rect2(pos-Vector2(73,24),Vector2(146,46)),SUN if i==index else PAPER,6)
		_type(pos+Vector2(0,8),role+"  "+p.name,21,PEN,true,135)
		if Year.penalty(p,role)>0: _txt(pos+Vector2(0,47),"−%d"%Year.penalty(p,role),19,SUN,true)
	_txt(Vector2(735,315),"打序          姓名           守位       守备     "+_condition_label(),20,MINT)
	var bench: Array = game.bench_here()
	var prompt := "候补     %d 人"%bench.size()
	if index>=0: prompt = "替换第 %d 棒    /    守备变化"%(index+1)
	_txt(Vector2(1264,315),prompt,22,MINT)
	var pool := bench.slice(game.roster_page*8,game.roster_page*8+8)
	for i in 9:
		_line_row(Vector2(725,333+i*54),492,"starter_"+str(i),yr.player(draft[i]),roles[i],i+1,0,index==i)
		if i<pool.size():
			var p := yr.player(pool[i])
			var role: String = roles[index] if index>=0 else p.main
			var old: int = Year.effective(yr.player(draft[index]),role).field if index>=0 else -1
			_line_row(Vector2(1250,333+i*54),527,"bench_"+str(p.id),p,role,0,old,false)
	if bench.size()>8:
		_choice("bench_more",Vector2(1250,766),527,47,focus_id=="bench_more")
	else:
		_ink(1265,798,"选中棒次后可查看守备差值" if index<0 else "括号中为换人后的守备变化",20,SUB,492)
	var problem: String = game.fixture.can_replace(draft,roles) if live else yr.valid_line(draft,roles,yr.eligible())
	if live and problem=="":
		var defense: Array = game.fixture.defense_for(draft,roles)
		for i in 9:
			if draft[i]!=defense[i]: problem += "换边由 "+yr.player(defense[i]).name+" 接任"+Year.role_name(roles[i])+"  "
	_ink(151,876,problem if problem!="" else "九个守位就绪",22,ORANGE if problem!="" else MINT,526)
	_action_row(["apply_line","back"] if live else ["line_mode","best","apply_line","back"],697,842,1080)

func _line_row(at: Vector2,w: int,id: String,p: Dictionary,role: String,n: int,old: int,marked: bool) -> void:
	var box := Rect2(at,Vector2(w,47))
	hits[id] = box
	var active := focus_id==id
	_panel(box,SUN if active else SEA if marked else Color("153c49"),5)
	var tint := PEN if active else PALE
	var accent := NIGHT if active else MINT
	var field: int = Year.effective(p,role).field
	var x := at.x+19
	var y := at.y+32
	_txt(Vector2(x,y),str(n) if n else "#%d"%p.number,20,accent)
	_ink(x+66,y,p.name,23,tint,122)
	_txt(Vector2(x+201,y),Year.role_name(role if n else p.main),21,tint)
	_txt(Vector2(x+303,y),str(field),23,CLAY if active and Year.penalty(p,role)>0 else ORANGE if not active and Year.penalty(p,role)>0 else tint)
	_txt(Vector2(x+393,y),"(%+d)"%(field-old) if n==0 and old>=0 else _condition_value(p),21,accent)

func _condition_label() -> String:
	return "疲劳"

func _condition_value(p: Dictionary) -> String:
	return str(p.fatigue)

func _calendar() -> void:
	_txt(Vector2(155,257),"赛 程     /     青汐高中",24,MINT)
	_txt(Vector2(1183,257),"已结束的比赛可回看战报",22,SUB)
	var i := 0
	var n := 0
	for t in Year.STAGES:
		var box := Rect2(150,279+i*61,1627,53)
		var saved: bool = n<data.games.size() and data.games[n].turn==t
		var id := "record_"+str(n)
		if saved: hits[id] = box
		var active := saved and focus_id==id
		var y := box.position.y+36
		_panel(box,SUN if active else DEEP if saved else Color("133240"),5)
		var tint := PEN if active else PALE if saved or yr.scheduled(t) else SUB
		_txt(Vector2(176,y),"%02d      %s"%[t,Year.TIMES[t-1]],23,tint)
		_ink(499,y,Year.STAGES[t],24,tint,272)
		_ink(806,y,"对  "+data.schedule[t] if saved or yr.scheduled(t) else "—",23,tint,210)
		if saved:
			var g: Dictionary = data.games[n]
			_ink(1071,y,"%d   –   %d       %d 局     %d 球"%[g.score[1],g.score[0],g.lines.size(),g.total],22,tint,373)
			_ink(1469,y,"已收藏" if g.id in data.yearbook else "查看战报",22,PEN if active else MINT,267)
			n += 1
		else:
			_ink(1071,y,"淘汰后训练" if data.defeat and yr.official(t) and t>data.defeat else "待晋级" if t>7 and yr.official(t) and data.turn<t else "本回合" if data.turn==t else "未开始",21,SUB)
		i += 1
	_ink(151,885,"春秋练习赛三局可平，夏季正式赛九局，平局以延长赛决胜。",24,PALE,1110)
	_action_row(["back"],1450,842,327)

func _confirmation() -> void:
	_panel(Rect2(150,243,1627,546),PAPER,11)
	if screen_name=="club_meeting":
		var m := yr.meeting()
		_ink(205,330,m.topic,32,SEA,1497)
		_ink(205,429,"队长    "+m.speaker,27,PEN,1489)
		_ink(205,521,"「"+m.line+"」",39,PEN,1502)
		draw_line(Vector2(205,573),Vector2(1710,573),LINEN,2)
		_ink(205,648,"提议    "+Year.COURSES[m.kind]+"      /      "+_names(m.ids),28,SEA,1503)
		_ink(205,720,"安排到第一个空时段，跳过已满两次或达到上限的队员。确认本回合后才结算。",23,CLAY,1486)
	elif screen_name=="club_confirm":
		_ink(199,327,yr.event(),45,PEN)
		_ink(966,323,"本回合有比赛，训练后进入赛前准备。" if yr.scheduled(data.turn) else "确认后结束本回合，全员恢复 12 点疲劳。",23,SEA,750)
		for i in 3:
			var group: Dictionary = data.training[i]
			var y := 425+i*104
			draw_line(Vector2(199,y-51),Vector2(1721,y-51),LINEN,2)
			_ink(199,y,"%02d      %s"%[i+1,Year.COURSES[group.type]],25,SEA,283)
			_ink(516,y,_names(group.ids,"两人考察" if group.type==10 else "自由活动"),28,PEN,918)
			_ink(1488,y,"疲劳 %+d"%Year.LOAD[group.type] if group.ids.size() else "—",23,SEA,212)
		var tired := []
		for uid in data.members:
			if yr.preview(uid).fatigue>=60: tired.append(uid)
		var note: String = "训练后疲劳较高    "+_names(tired,"无人")
		if data.turn==24: note = "毕业后将封存本年成绩与学长传承，未结对的物品留在陈列柜。"
		if data.turn==6: note = "正式登记共 %d 人。确认后锁定名单和年度目标。"%data.registered.size()
		_ink(199,738,note,25,CLAY,1510)
	elif screen_name=="club_replace":
		_ink(208,391,"重新开始第一学年？",48,CLAY)
		_ink(208,507,"将替换自动档。保留手动档、设置和已读故事索引，重新招募队员。",31,PEN,1491)
		_ink(208,603,"选择取消可回到原进度。建议先写入手动档。",26,SEA)
	else:
		_ink(208,391,"补招  /  "+Year.role_name(yr.emergency_need()),44,PEN)
		_ink(208,507,"普通社员    各项能力 40。投手球速 120 km/h，会投四缝线与变速球。",26,SEA,1488)
		if data.members.size()>=24 and yr.standby():
			_ink(208,603,"名单已满，确认将把 "+yr.player(yr.standby()).name+" 转入陪练。",27,CLAY)
	_row(842,408)

func _score_card(away: String,scores: Array,caption: String) -> void:
	_panel(Rect2(150,231,1627,158),PAPER,9)
	_ink(191,283,caption,22,SEA,1532)
	_txt(Vector2(470,357),"青汐高中",40,PEN,true)
	_txt(Vector2(962,355),"%d    –    %d"%[scores[1],scores[0]],56,CLAY,true)
	_txt(Vector2(1469,357),away,40,PEN,true)

func _simcast() -> void:
	var fixture = game.fixture
	_score_card(s.teams[0],s.score,"%s    ·    第 %d 局%s     /     %d 球     /     %s"%[yr.event(),s.inning,"上" if s.side==0 else "下",s.version,"青汐进攻" if s.side else "青汐守备"])
	_panel(Rect2(150,415,1627,392),DEEP,10)
	_txt(Vector2(201,489),"%s   投    vs    %s   打"%[s.players[s.fielder("P")].name,s.players[s.batter()].name],35)
	_txt(Vector2(201,560),"%d 坏球      %d 好球      %d 出局"%[s.balls,s.strikes,s.outs],29,MINT)
	_rule(Vector2(201,598),986)
	_ink(201,655,"上一球    "+(_headline(fixture.ump.book.latest()) if s.version else "等待第一球"),24,PALE,980)
	_ink(201,718,fixture.signal_text if fixture.signal_text!="" else "已预约换人" if game.need_sub else "已预约下一打席" if fixture.reserved else "模式与预约在下一打席生效，换人在死球时执行。",24,SUN,990)
	_ink(201,765,"指定球员    "+yr.player(fixture.watch_id).name+"       当前    "+Year.MODES[fixture.scheme],22,SUB,966)
	var center := Vector2(1468,602)
	_diamond(center,114,SEA,5)
	for i in 3:
		var pos: Vector2 = center+[Vector2(114,0),Vector2(0,-114),Vector2(-114,0)][i]
		_diamond(pos,19,SUN if s.bases[i] else SUB,7)
		if s.bases[i]: _txt(pos+Vector2(0,53),s.players[s.bases[i]].name,23,SUN,true)
	_mark(center+Vector2(0,114),.52)
	_row(843,315)

func _moment(e: Dictionary) -> String:
	return "%d 局    第 %d 球    %s 对 %s    %s    %d 人得分"%[e.inning,e.pitch,e.pitcher,e.batter,CALL.get(e.call,e.call),e.runs]

func _receipt() -> void:
	var g: Dictionary = game.past_game() if screen_name=="club_old_game" else data.games[game.selection]
	var outcome := "平局" if g.winner<0 else "胜利" if g.winner==1 else "落败"
	_score_card(g.opponent,g.score,"%s     /     %s     /     %d 局     ·     %d 球     ·     %d 次换人"%[g.title,outcome,g.lines.size(),g.total,g.changes.size()])
	_panel(Rect2(150,408,1627,268),DEEP,8)
	var start: int = game.inning_page*18
	var lines: Array = g.lines.slice(start,start+18)
	for i in lines.size():
		var x := 430+i*52
		_txt(Vector2(x,467),str(i+1+start),19,SUB,true)
		for side in 2:
			var n: int = lines[i][side]
			_txt(Vector2(x,551+side*76),"×" if n<0 else str(n),26,SUN if n>0 else PALE,true)
	_txt(Vector2(204,551),g.opponent,29)
	_txt(Vector2(204,627),"青汐",29,MINT)
	for i in 4:
		var x := 1410+i*93
		_txt(Vector2(x,467),["得分","安打","保送","三振"][i],20,MINT,true)
		for side in 2:
			var line: Dictionary = g.teams[side]
			_txt(Vector2(x,551+side*76),str([line.R,line.H,line.BB,line.K][i]),29,SUN if i==0 else PALE,true)
	_rule(Vector2(198,490),1528)
	_ink(158,736,"转折球    "+_moment(g.moment),26,SUN,1576)
	var history: Dictionary = yr.season(g.year)
	var note: String = history.review if g.turn==history.defeat else "本场正式出赛每人获得 4 点专项经验。" if yr.official(g.turn) else "练习赛只累计出场记录与疲劳。"
	if data.phase=="report" and data.turn_gain.size(): note += "    "+"    ".join(data.turn_gain.slice(0,2))
	_ink(158,794,note,23,SUB,1599)
	_row(843,minf(310.,1580./game.items().size()))
