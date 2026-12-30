extends "res://ui/live.gd"
const BatInfo = preload("res://simulation/batting_review.gd")
const Match = preload("res://simulation/showcase.gd")
const NIGHT := Color("072331")
const DEEP := Color("0b3440")
const PALE := Color("fff6df")
const MINT := Color("91e3cb")
const SUN := Color("ffcb62")
const TEAMS := ["白岬工业","青汐高中"]
const NAMES := {"title":"最后一局","welcome":"第一次上场","setup":"快速比赛","training":"打击训练",
	"settings":"设置","audio":"声音与震动","assist":"操作辅助","keys":"按键配置","special_keys":"特色操作按键","pause":"比赛暂停",
	"confirm":"请确认","history":"记分簿","box":"逐局成绩","details":"转折球","drill_end":"训练报告"}
var q: Match
var screen_name: String
var options: Dictionary
var size_scale := 1.0

func _field_key(id: String) -> String:
	return game.key_name(id,game.pad)

func _assisted() -> bool:
	return q.assist and q.batting

func _inset_center() -> Vector2:
	return Vector2(left.x+226 if q.pitcher_row.left else right.x-226,size.y*.50)

func _pitch_values() -> Dictionary:
	var man := q.pitcher_row
	return {"kind":q.repertoire[q.kind],"vmax":man.vmax,"control":man.control,"stamina":s.stamina[1-q.pitch_side]/(70+.6*man.endurance)}

func _draw() -> void:
	if not game or not game.profile:
		return
	hits.clear()
	left = size*.05
	right = Vector2(size.x-left.x,left.y)
	bottom = size.y-left.y
	mid = size.x*.50
	q = game.quick
	options = game.opt
	size_scale = [1.0,1.25,1.50][options.size]
	screen_name = game.page
	if q:
		duel = q
		d = q
		play = q.live
		s = q.match_state
		waiting = q.ready()
		hot = q.state==Drill.PLAY and not q.resolved
	_draw_page()
	if game.banner_left>0:
		_tag(Vector2(mid,bottom-40),game.banner,GOLD,22)
	if game.capture!="":
		_tag(Vector2(mid,bottom-110),"按下新按键   ·   Esc 取消",GOLD,26)

func _draw_page() -> void:
	match screen_name:
		"": _field_screen()
		"title","welcome","setup","training","settings","assist","audio","keys","special_keys": _side_menu()
		"card": _match_card()
		"pause","confirm": _modal()
		"pitch_result","practice_result","lesson_result":
			_field_screen()
			hits.clear()
			_verdict()
		"change": _change()
		"finish": _finish()
		"box": _box_score()
		"details","history": _records()
		"drill_end": _training_stats()

func _type(at: Vector2, text: String, px: int, color := PALE, centered := false, max_width := 0.0) -> void:
	var fs := roundi(px*size_scale)
	if max_width>0:
		while fs>17 and _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>max_width:
			fs -= 1
	_txt(at,text,fs,color,centered)

func _slug(p: Vector2, title: String, w := 180.0) -> void:
	_panel(Rect2(p,Vector2(w,41)),SEA,5)
	_txt(p+Vector2(w*.5,29),title,21,PALE,true)

func _mark(pos: Vector2, scale_factor := 1.0) -> void:
	draw_circle(pos,37*scale_factor,PALE,true,-1,true)
	for h in [-1,1]:
		for i in range(-5,6):
			var a := i*.125
			var offset := Vector2(h*(45-33*cos(a)),33*sin(a))
			var slant := Vector2(h*cos(a+.25),-sin(a+.25))*3.7
			draw_line(pos+(offset-slant)*scale_factor,pos+(offset+slant)*scale_factor,Color("d46747"),2.7*scale_factor,true)

func _choice(id: String, p: Vector2, w: float, h: float, selected: bool, number := 0) -> void:
	var rect := Rect2(p,Vector2(w,h))
	hits[id] = rect
	var active: bool = not game.pad and rect.has_point(get_local_mouse_position())
	var bg := SUN if selected else MUTED if active else Color("153f4c")
	var fg := NIGHT if selected else PALE
	_panel(rect,bg,7)
	var x := 23.0
	if number:
		_txt(p+Vector2(22,h*.5+8),"%02d"%number,19,SEA if selected else FOAM)
		x += 48
	var val: String = game.value(id)
	var fs := mini(28,int(h*.46))
	var label: String = game.label(id)
	var avail := w-x-44 if val=="" else w*.51
	var px := mini(roundi(fs*size_scale),int(h*.61))
	while px>17 and _font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>avail:
		px -= 1
	_txt(p+Vector2(x,(h+px*.71)*.5),label,px,fg)
	if val!="":
		_type(p+Vector2(w*.751,h*.5+9),"‹  "+val+"  ›",20,NIGHT if selected else MINT,true,w*.43)
	elif selected:
		var a := p+Vector2(w-27,h*.5)
		draw_polyline(PackedVector2Array([a+Vector2(-6,-7),a+Vector2(1,0),a+Vector2(-6,7)]),NIGHT,3,true)

func _list(p: Vector2,w: float,h: float,gap := 10.0,number := false) -> void:
	var entries: Array = game.items()
	for i in entries.size():
		_choice(entries[i],p+Vector2(0,i*(h+gap)),w,h,i==game.cursor,i+1 if number else 0)

func _footer() -> void:
	_txt(Vector2(left.x,bottom-4),key("↑ ↓  选择     ← →  调整     Enter  确认     Esc  返回","十字键  选择与调整      A  确认      B  返回"),20,SUB)

func _side_menu() -> void:
	var big := screen_name=="title"
	var width := 748.0 if big else 766.0
	var far := Vector2(width+115,0)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,far,Vector2(width-47,size.y),Vector2(0,size.y)]),Color("082836f6"))
	draw_line(far,Vector2(width-47,size.y),MINT,5,true)
	draw_line(far+Vector2(15,0),Vector2(width-32,size.y),Color("fffbe8b8"),2,true)
	_mark(left+Vector2(34,40),.84)
	_txt(left+Vector2(88,50),"青 汐 高 中     /     棒 球 部",23,MINT)
	if big:
		var title := left+Vector2(-5,270)
		_txt(title+Vector2(6,8),"最后一局",125,SEA)
		draw_string_outline(_font,title,"最后一局",HORIZONTAL_ALIGNMENT_LEFT,-1,125,3,PALE)
		_txt(title,"最后一局",125,PALE)
		_txt(left+Vector2(3,332),"L A S T    I N N I N G",27,SUN)
		_list(left+Vector2(0,364),535,60,7,true)
		_panel(Rect2(Vector2(right.x-319,bottom-74),Vector2(319,74)),DARK)
		_txt(Vector2(right.x-296,bottom-28),"青汐高中棒球场    /    晴",23,PALE)
	else:
		_txt(left+Vector2(0,155),NAMES[screen_name],57,PALE)
		var count: int = game.items().size()
		var height := minf(78,630.0/count)
		var y := 230 if count<9 else 193
		_list(left+Vector2(0,y),546,height,7)
		var note := ""
		match screen_name:
			"setup": note = "三局同分算平局。特色规则开放特长、觉醒、盗垒和极限接球。"
			"training": note = "指定区域练习或混投十球，不计入比赛成绩。"
			"welcome": note = "先听球，再挥棒，最后学会放过坏球。教学随时可重开。"
			"keys","special_keys": note = "选中动作后按确认，再按下新键。冲突时保留原键。"
			"assist": note = "横向修正减小四分之一的左右瞄准偏差。"
			"audio": note = "听清投球、击球和手套声，所有重要判定均有字幕。"
			"settings": note = "设置会保存在本机。快速赛进度仅保留到离开比赛。"
		var a := Vector2(right.x-775,bottom-105)
		_panel(Rect2(a,Vector2(775,105)),DARK)
		_type(a+Vector2(387,64),note,23,PALE,true,715)
	_footer()

func _shade() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("061e2ba8"))

func _row(y: float, w: float, h := 68.0) -> void:
	var list: Array = game.items()
	var x := mid-(w*list.size()+14*(list.size()-1))*.5
	for i in list.size():
		_choice(list[i],Vector2(x+i*(w+14),y),w,h,i==game.cursor)

func _match_card() -> void:
	_shade()
	_txt(Vector2(mid,155),"青汐高中棒球场   /   三局快速赛",35,PALE,true)
	for i in 2:
		var school: int = options.school if i==options.side else 1-options.school
		var p := Vector2(mid-760+i*780,233)
		_panel(Rect2(p,Vector2(740,552)),NIGHT,18)
		_panel(Rect2(p,Vector2(740,12)),MINT if school else ORANGE,4)
		_slug(p+Vector2(43,53),("先攻" if not i else "后攻")+("  ·  你" if i==options.side else "  ·  电脑"))
		_txt(p+Vector2(38,186),TEAMS[school],66)
		_type(p+Vector2(43,257),"林川     右投     140 km/h" if school else "黑崎     左投     151 km/h",28,MINT)
		_type(p+Vector2(43,312),"四缝线    滑球    变速球" if school else "四缝线    曲球    指叉球",23,SUB)
		_rule(p+Vector2(43,357),648)
		for j in 3:
			var x := 43+j*215
			_txt(p+Vector2(x,413),"%d 棒"%(j+1),21,GOLD)
			_type(p+Vector2(x,480),Match.State.DEFAULT_NAMES[school][j],31)
	_row(873,343,78)

func _modal() -> void:
	_shade()
	var confirm := screen_name=="confirm"
	var title := str(NAMES[screen_name])
	if confirm:
		title = {"exit":"退出游戏？","restart":"从头再来？","quit":"离开这场比赛？"}[game.pending]
	var height: float = 190+game.items().size()*85
	var p := Vector2(mid-355,(size.y-height)*.5)
	_panel(Rect2(p,Vector2(710,height)),NIGHT,19)
	_txt(p+Vector2(355,67),title,39,PALE,true)
	_txt(p+Vector2(355,115),"本场进度将清除，设置保留" if confirm and (game.pending!="exit" or game.match_game) else "最后一局    /    青汐高中",22,MINT,true)
	_list(p+Vector2(63,157),584,69,14)

func _inning(n: int) -> String:
	return ["一","二","三","四","五","六","七","八","九"][n-1] if n<=9 else str(n)

func _score() -> void:
	if q.exercise:
		var title := "赛后练习" if game.mode_name=="rehearse" else "打击训练   %d / 10"%mini(q.group.size()+int(not q.resolved),10)
		if game.mode_name=="lesson":
			title = "%02d   %s"%[game.lesson+1,game.LESSONS[game.lesson]]
		_panel(Rect2(left,Vector2(368,108)),DARK)
		_txt(left+Vector2(20,44),title,30,GOLD)
		_txt(left+Vector2(20,85),"%s   %s     %.1f km/h"%[q.pitcher_row.name,Pitch.LABELS[d.pitch.kind],d.pitch.launch.length()*3.6],22)
		return
	_panel(Rect2(left,Vector2(365,166)),DARK,11)
	_panel(Rect2(left+Vector2(0,55*s.side),Vector2(365,55)),SEA,4)
	for i in 2:
		var y := 40+i*55
		_txt(left+Vector2(17,y),s.teams[i],30)
		_txt(left+Vector2(127,y),str(s.score[i]),40,PALE,true)
		if i==q.player_side:
			_txt(left+Vector2(160,y-3),"你",18,GOLD)
	_txt(left+Vector2(224,38),(_inning(s.inning))+"局"+("上" if s.side==0 else "下"),27)
	_txt(left+Vector2(224,91),"换边" if q.change_ends() else "进攻" if q.batting else "守备",23,GOLD)
	var outs := s.outs
	if q.ruling.get("status")=="live":
		outs += q.ruling.outs.size()
		if q.ruling.pending.size():
			_txt(left+Vector2(292,91),"○+%d"%q.ruling.pending.size(),19,GOLD)
	for j in 3:
		var p := left+Vector2(17+116*j,149)
		var count: int = [s.balls,s.strikes,outs][j]
		_txt(p,["B","S","O"][j]+" "+str(count),22)
		for k in (3 if j==0 else 2):
			var at := p+Vector2(53+17*k,-8)
			var tint: Color = [MINT,GOLD,ORANGE][j] if k<count else MUTED
			if j==1:
				_diamond(at,6,tint,4)
			elif j==2:
				draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),tint)
			else:
				draw_circle(at,6,tint,true,-1,true)

func _tag(center: Vector2,text: String,color := CLOUD,fs := 21) -> void:
	var px := roundi(fs*minf(1.25,size_scale))
	var w := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+37
	_panel(Rect2(center-Vector2(w*.5,px),Vector2(w,2*px)),DARK if options.opaque else Color("082535c7"))
	_txt(center+Vector2(0,px*.35),text,px,color,true)

func _field_screen() -> void:
	if game.tracking:
		_field()
	elif d.path:
		_track_hit()
	elif not d.resolved:
		_guide()
		if hot:
			_track_ball()
	else:
		_zone()
		_marker(_screen(d.pitch.actual),GOLD,11)
	if options.contrast and ((hot and d.t>0) or d.path) and not game.camera.is_position_behind(game.lineup.ball.position):
		var point := _screen(game.lineup.ball.position)
		draw_arc(point,10,0,TAU,30,NIGHT,3,true)
		draw_arc(point,12,0,TAU,30,GOLD,1.6,true)
	if options.flash and d.path and d.swing.barrel() and play.now<.08:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.90,.57,.08*(1-play.now/.08)))
	_score()
	if not q.exercise and d.state not in [Drill.AIM,Drill.CHARGE,Drill.RETURNING]:
		_map()
	if screen_name!="":
		return
	if d.path or play.steal_play:
		_live_keys()
		return
	if d.resolved:
		_tag(Vector2(mid,bottom-84),CALL.get(d.ruling.get("call",""),"判定中"),GOLD,28)
		return
	if game.mode_name=="lesson":
		_btn(Vector2(right.x-205,left.y),205,57,"skip","跳过教学")
		_tag(Vector2(mid,left.y+54),["观察直球出手与过板，球进框才考虑挥棒","鼠标或摇杆瞄准，指针到下方亮区时按普通棒","观察变化球下坠，忍住不挥"][game.lesson],GOLD,24)
	elif q.derby:
		_tag(Vector2(right.x-136,left.y+38),"十球挑战    ·    无风",MINT,22)
	elif q.exercise:
		_tag(Vector2(right.x-136,left.y+38),"训练速度    "+game.TRAIN_SPEED[q.pace],MINT,22)
	var batter := Vector2(left.x,bottom-102)
	var pitcher := Vector2(right.x-353,bottom-102)
	_panel(Rect2(batter,Vector2(336,102)),DARK)
	_txt(batter+Vector2(20,40),"%d 棒    %s   ·   %s打"%[s.order[q.pitch_side].find(play.runners.batter)+1 if q.row.has("number") else play.runners.batter%10,q.row.name,"左" if q.row.left else "右"],26)
	_txt(batter+Vector2(20,80),"集中   "+("关闭" if not q.allow_focus else "不限" if q.exercise else str(s.focus[q.pitch_side]))+"     "+key("Esc","Menu")+"   暂停",20,MINT)
	var stamina: float = _pitch_values().stamina
	_panel(Rect2(pitcher,Vector2(353,102)),DARK)
	if q.derby:
		_txt(pitcher+Vector2(20,40),"发球机    ·    四缝线",25)
		_txt(pitcher+Vector2(20,80),"%.1f km/h    出区自动重投"%(q.pitch.launch.length()*3.6),21,MINT)
	else:
		_txt(pitcher+Vector2(20,40),"%s   ·   %s投    %d 球"%[q.pitcher_row.name,"左" if q.pitcher_row.left else "右",q.ump.book.people.get(s.fielder("P"),{}).get("P",0) if q.pitcher_row.has("school") else s.pitch_count[1-q.pitch_side]],25)
		draw_line(pitcher+Vector2(21,75),pitcher+Vector2(201,75),MUTED,11)
		draw_line(pitcher+Vector2(21,75),pitcher+Vector2(21+180*stamina,75),GOLD if stamina<.3 else MINT,11)
		_txt(pitcher+Vector2(227,82),"体力 %.0f%%"%(stamina*100),20)
	if q.batting:
		if waiting:
			_btn(Vector2(mid-188,bottom-193),376,76,"enter",key("Enter","A")+"     准备打击",false,26,true)
		elif d.rhythm:
			_timing()
		var instructions := key("左键  普通    右键  强挥    %s  短打"%game.key_name("bunt",false),"A  普通    %s  强挥    LB  短打"%game.key_name("power",true))
		if q.allow_focus: instructions += "    "+key(game.key_name("focus",false),"LT")+"  集中"
		_tag(Vector2(mid,bottom-50),instructions,PALE,22)
	elif d.state==Drill.SELECT:
		var p := Vector2(left.x if q.pitcher_row.left else right.x-386,left.y+267)
		_panel(Rect2(p,Vector2(386,333)),DARK)
		_txt(p+Vector2(24,48),"01    选择球种",26,GOLD)
		for i in mini(3,q.repertoire.size()):
			var slot: int = q.repertoire[i]
			var label := "%s    %s     %.0f km/h"%[key(str(i+1),["←","↑","→"][i]),Pitch.LABELS[slot],q.pitcher_row.vmax*Pitch.RATIOS[slot]]
			_btn(p+Vector2(20,74+i*83),346,68,"slot"+str(i),label,i==q.kind,23)
		if options.guide:
			_tag(Vector2(mid,bottom-57),"选球种   →   瞄准   →   锁力度   →   定出手",MINT,22)
	elif hot:
		_tag(Vector2(mid,bottom-50),Pitch.LABELS[d.pitch.kind]+"     %.1f km/h"%(d.pitch.launch.length()*3.6),GOLD)
	else:
		_pitch_panel()
		_throwing()

func _verdict() -> void:
	var p := Vector2(mid-477,bottom-258)
	_panel(Rect2(p,Vector2(954,258)),DARK,13)
	var result := _explain()
	var r := q.ruling
	if r.status=="committed" and r.call=="home_run" and q.exercise:
		result = ["全垒打","落地前越过外墙"]
	if r.status=="committed" and r.call=="fair" and not r.outs.is_empty() and r.outs[-1].kind=="before_first" and r.outs.size()==1:
		result[0] = "一垒封杀"
	var note: String = result[1]
	if r.get("reason")=="swing_miss":
		var ms := q.swing.delta_ms
		note = ("慢" if ms>0 else "早")+" %.0f 毫秒    横差 %+.1f cm    竖差 %+.1f cm"%[absf(ms),q.swing.diff.x,q.swing.diff.y]
	elif r.get("reason")=="ball":
		var p_at := q.pitch.actual
		var offsets := [Match.F.LOW-p_at.y,p_at.y-Match.F.HIGH,absf(p_at.x)-Match.F.WIDTH*.5]
		var cm: float = offsets.max()*100
		note = ["低于框","高于框","偏出侧边"][offsets.find(offsets.max())]+" %.1f cm"%cm
	if game.mode_name=="lesson":
		result[0] = "通过    "+result[0] if game.pass_lesson else "再试试    "+result[0]
		note = ["过板点已标出。进框的球值得出棒，出框可以放过。","成功碰球！下一步练习不挥棒。" if game.pass_lesson else "瞄准球心，在下方亮区按普通棒。","这次放过得好，低球出框算坏球。" if game.pass_lesson else "这球落到框下了。下次试试放过。"][game.lesson]
		if not game.pass_lesson and game.misses>=3:
			note += "  下次为慢速。"
	elif game.hint!="":
		note = game.hint
	elif q.exercise:
		note = "观察过板位置，确认好坏球。"
		if d.swing.mode!=Swing.TAKE:
			note = "出棒差 %+.0f ms     横差 %+.1f cm     竖差 %+.1f cm"%[d.swing.delta_ms,d.swing.diff.x,d.swing.diff.y]
	_txt(p+Vector2(29,52),result[0],33,GOLD)
	_txt(p+Vector2(580,50),"%s     %.1f km/h"%[Pitch.LABELS[q.pitch.kind],q.pitch.launch.length()*3.6],23,MINT)
	_type(p+Vector2(29,104),note,23,PALE,false,887)
	if screen_name=="pitch_result":
		var prompt := "挑战结算" if q.result.size() else "终场" if s.finished else "换边" if q.change_ends() else "下一球"
		_btn(p+Vector2(29,148),335,70,"next_ball",key("Enter","A")+"    "+prompt,false,24,true)
		_txt(p+Vector2(408,193),"%s    %d    –    %d    %s"%[s.teams[0],s.score[0],s.score[1],s.teams[1]],28,PALE)
	else:
		_row(bottom-101,280)

func _change() -> void:
	_shade()
	var p := Vector2(mid-560,size.y*.5-170)
	_panel(Rect2(p,Vector2(1120,340)),NIGHT,19)
	_txt(p+Vector2(560,82),(_inning(s.inning))+"局"+("上半" if s.side==0 else "下半")+"   ·   "+s.teams[s.side]+"进攻",37,MINT,true)
	_txt(p+Vector2(560,190),"%s     %d    –    %d     %s"%[s.teams[0],s.score[0],s.score[1],s.teams[1]],61,PALE,true)
	_row(p.y+230,300)

func _finish() -> void:
	var verdict := "平局" if s.winner<0 else "胜利" if s.winner==q.player_side else "惜败"
	var p := Vector2(right.x-812,194)
	_panel(Rect2(p,Vector2(812,685)),NIGHT,20)
	_panel(Rect2(p,Vector2(812,11)),SUN,6)
	_mark(p+Vector2(102,101),.79)
	_txt(p+Vector2(162,111),"三 局 快 速 赛    /    终 场",27,MINT)
	_txt(p+Vector2(406,251),verdict,83,GOLD,true)
	_rule(p+Vector2(62,298),688)
	for i in 2:
		var x := 209+394*i
		_txt(p+Vector2(x,368),s.teams[i]+("   ·   你" if i==q.player_side else ""),34,PALE,true)
		_txt(p+Vector2(x,481),str(s.score[i]),94,SUN if s.winner==i else PALE,true)
	_txt(p+Vector2(406,462),"–",65,MINT,true)
	_choice("report",p+Vector2(126,552),560,83,true)

func _box_score() -> void:
	_shade()
	var f: Dictionary = game.final_page
	var p := Vector2(mid-813,123)
	_panel(Rect2(p,Vector2(1626,822)),NIGHT,18)
	_txt(p+Vector2(62,92),"逐局成绩",51)
	_txt(p+Vector2(1124,85),("强校" if f.settings.strong else "入门" if f.settings.easy else "标准")+("    ·    特色三局" if q.features else "    ·    三局快速赛"),24,MINT)
	var headings := ["一","二","三","得分","安打","保送","三振","投球"]
	for i in headings.size():
		_txt(p+Vector2(360+i*152,187),headings[i],24,FOAM,true)
	for side in 2:
		var y := 263+side*89
		var line: Dictionary = f.summary[side]
		if side==q.player_side:
			_panel(Rect2(p+Vector2(46,y-51),Vector2(1533,77)),SEA)
		_txt(p+Vector2(73,y),s.teams[side]+("   ·   你" if side==q.player_side else ""),31)
		var cols := [f.lines[0][side],f.lines[1][side],f.lines[2][side],line.R,line.H,line.BB,line.K,line.P]
		for i in cols.size():
			var val := "×" if cols[i]==-1 else str(cols[i])
			_txt(p+Vector2(360+i*152,y),val,39 if i==3 else 31,GOLD if i==3 else PALE,true)
	_rule(p+Vector2(61,414),1504)
	_slug(p+Vector2(62,464),"转折球")
	var e: Dictionary = f.turn
	_type(p+Vector2(279,498),_headline(e),30,PALE,false,1230)
	_type(p+Vector2(64,581),_detail(e),24,MINT,false,1450)
	_txt(p+Vector2(63,647),"打击复盘可以逐球查看两队表现，选择任意一球回放或重练。",22,SUB)
	_row(842,207 if game.items().size()==7 else 256,71)

func _headline(e: Dictionary) -> String:
	return "%d 局%s    第 %d 球     %s  对  %s     %s"%[e.before.inning,"上" if e.side==0 else "下",e.pitch,e.pitcher_name,e.batter_name,CALL.get(e.call,e.call)]

func _detail(e: Dictionary) -> String:
	var state: Dictionary = e.before
	var outcome := "形成 %d 个出局"%e.outs.size()
	if e.scorers.size():
		outcome = "%d 人得分"%e.scorers.size()
	elif not e.outs.size():
		outcome = "安全上垒" if e.hit else CALL.get(e.call,e.call)
	return "投前  %d – %d      %d 坏 %d 好    %d 出局      %s   %.1f km/h      %s"%[state.score[0],state.score[1],state.balls,state.strikes,state.outs,Pitch.LABELS[e.kind],3.6*e.speed,outcome]

func _records() -> void:
	_shade()
	var p := Vector2(mid-720,165)
	_panel(Rect2(p,Vector2(1440,750)),NIGHT,15)
	_txt(p+Vector2(53,84),NAMES[screen_name],45,GOLD)
	var history := q.ump.book.history()
	if history.is_empty():
		_txt(p+Vector2(720,367),"第一球判定后会记在这里",33,FOAM,true)
	else:
		var e: Dictionary = game.final_page.turn if screen_name=="details" else history[game.review_index]
		_type(p+Vector2(54,170),_headline(e),33,PALE,false,1295)
		_type(p+Vector2(54,244),_detail(e),24,FOAM,false,1325)
		var c := p+Vector2(274,438)
		_plate_map(c,294)
		_marker(_dot(c,e.location,294,1),GOLD,10)
		_txt(c+Vector2(0,143),"过板点    ·    "+BatInfo.ACTION.get(e.action,"—"),21,SUB,true)
		for side in 2:
			var st: Dictionary = e.before if side==0 else e.after
			var at := p+Vector2(706+side*405,427)
			_diamond(at,88,MINT,3)
			for i in 3:
				var pos := at+Vector2.RIGHT.rotated(-i*PI/2)*88
				if st.bases[i]:
					_chip(pos,st.bases[i],true)
				else:
					_diamond(pos,10,PALE,3)
			_txt(at+Vector2(0,151),("投前    " if side==0 else "判定后    ")+"%d – %d"%st.score,25,PALE,true)
	_row(793,238)

func _training_stats() -> void:
	_shade()
	var p := Vector2(mid-582,134)
	_panel(Rect2(p,Vector2(1164,795)),NIGHT,20)
	_txt(p+Vector2(64,90),"训练报告    /    %d 球"%q.group.size(),43,GOLD)
	var data := q.stats()
	var labels := ["好球出棒率","坏球放过率","击球率","出棒时间差中位数","平均横差 / 竖差   cm"]
	for i in 5:
		var y := 190+91*i
		_txt(p+Vector2(67,y),labels[i],28)
		_txt(p+Vector2(812,y),data[["strike","hold","contact","median","bias"][i]],34,MINT,true)
		_rule(p+Vector2(65,y+30),1031)
	_row(800,354,77)
