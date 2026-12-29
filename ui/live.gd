## A4/G1. The score bug reads committed state. Hollow runs are provisional.
extends "res://ui/practice.gd"
const Duel = preload("res://simulation/duel.gd")
const Defense = preload("res://simulation/fielding.gd")
const BASE := ["本垒","一垒","二垒","三垒","本垒"]
const ROLE := {"SS":"游击","2B":"二垒手","1B":"一垒手","3B":"三垒手","C":"捕手","P":"投手","RF":"右外野","CF":"中外野","LF":"左外野"}
const TITLE := ["右外野飞球","游击滚地球","强挥挑战","自由投打"]
const CALL := {"ball":"坏球","foul":"界外球","called_strike":"看球好球","swing_miss":"挥空",
	"walk":"四坏保送","strikeout":"三振出局","fair":"界内球","catch":"接杀","home_run":"全垒打",
	"ground_double":"场地二垒打","infield_fly":"内野高飞球"}
var duel: Duel
var play: Duel.Live
var s: Duel.State

func _pitch_values() -> Dictionary:
	var row := duel.pitcher_row
	return {"kind":Duel.SLOTS[d.kind],"vmax":row.vmax,"control":row.control,"stamina":s.stamina[0]/(70+.6*row.endurance)}

func _inset_center() -> Vector2:
	return Vector2(left.x+226,size.y*.49)

func _bat_skill() -> float:
	return duel.row.contact

func _draw() -> void:
	if not game or not game.session:
		return
	duel = game.duel
	d = duel
	s = duel.match_state
	play = duel.live
	hits.clear()
	left = size*.05
	right = Vector2(size.x-left.x,left.y)
	bottom = size.y-left.y
	mid = size.x*.5
	waiting = d.ready()
	hot = d.state==Drill.PLAY and not d.resolved
	if game.tracking:
		_field()
	elif not d.path:
		if duel.scenario==Duel.FREE and not d.resolved:
			_guide()
		else:
			_zone()
		if d.resolved:
			_marker(_screen(d.pitch.actual),GOLD,10)
		elif hot:
			_track_ball()
	elif d.path:
		_track_hit()
	_score()
	_map()
	if d.state==Drill.REVIEW:
		_outcome_card()
	elif d.path:
		_live_keys()
	else:
		_pitch_ui()
	if d.notice_left>0:
		_tag(Vector2(mid,bottom-142),d.notice,GOLD)
	if d.paused:
		hits.clear()
		if game.log_visible:
			_history()
		else:
			_pause_menu()

func _score() -> void:
	_panel(Rect2(left,Vector2(348,135)),DARK,11)
	_panel(Rect2(left+Vector2(0,42),Vector2(348,44)),SEA,0)
	for i in 2:
		var y := 31+i*43
		_txt(left+Vector2(20,y),["白岬","青汐"][i],25)
		_txt(left+Vector2(111,y),str(s.score[i]),30,CLOUD,true)
	_txt(left+Vector2(162,31),"三局下半",21,GOLD)
	_txt(left+Vector2(162,73),"青汐进攻" if d.batting else "白岬守备",21)
	var info := d.ruling
	var outs := s.outs
	if info.get("status")=="live":
		outs += info.outs.size()
		if info.pending.size()>0:
			_txt(left+Vector2(252,73),"○ +%d"%info.pending.size(),20,GOLD)
	for j in 3:
		var a := left+Vector2(18+111*j,119)
		var count: int = [s.balls,s.strikes,outs][j]
		var color: Color = [LIGHT,GOLD,ORANGE][j]
		_txt(a,["B","S","O"][j]+" "+str(count),19)
		for k in (3 if j==0 else 2):
			draw_circle(a+Vector2(48+17*k,-7),6,color if count>k else MUTED,true,-1,true)
	if play.field.shifted or play.field.in_close:
		_txt(left+Vector2(12,165),"角内野前移 3 m" if play.field.in_close else "外野横移 3 m",18,DARK)

func _map() -> void:
	var p := right-Vector2(261,0)
	_panel(Rect2(p,Vector2(261,222)),DARK,11)
	var c := p+Vector2(131,111)
	_diamond(c,79,Color("83bea6"),2.3)
	var relay := play.throws
	var base := relay.request if relay.request else relay.target if relay.target else relay.guard
	for i in range(1,5):
		var b: Vector3 = Defense.BAG[i]
		var pos := c+Vector2(b.x,b.z+D.CORNER)*(79.0/D.CORNER)
		_diamond(pos,12,GOLD if i==base else CLOUD,3)
		if i==base:
			_diamond(pos,20,GOLD,2)
	if d.ruling.get("status")=="committed":
		for i in 3:
			if s.bases[i]:
				var b: Vector3 = Defense.BAG[i+1]
				_chip(c+Vector2(b.x,b.z+D.CORNER)*(79.0/D.CORNER),s.bases[i],true)
		return
	for m in play.runners.men.values():
		if m.status!="on" or (not d.path and not m.origin):
			continue
		var a := c+Vector2(m.pos.x,m.pos.z+D.CORNER)*(79.0/D.CORNER)
		var active: bool = d.batting and play.runners.selected in [-1,m.origin]
		if m.away or m.queued:
			var b: Vector3 = Defense.BAG[m.to if m.away else m.base+1]
			_arrow(a,c+Vector2(b.x,b.z+D.CORNER)*(79.0/D.CORNER),GOLD if active else FOAM)
		_chip(a,m.id,active)
	if base>0:
		_txt(c+Vector2(0,7),("守" if relay.guard==base else "传")+BASE[base],17,GOLD,true)
		var target: Vector3 = Defense.BAG[base]
		if relay.leg.size()>0:
			var dest := c+Vector2(target.x,target.z+D.CORNER)*(79.0/D.CORNER)
			var from := c+Vector2(play.ball.x,play.ball.z+D.CORNER).limit_length(D.CORNER)*(79.0/D.CORNER)
			_arrow(from,dest,ORANGE)

func _arrow(a: Vector2,b: Vector2,color: Color) -> void:
	if a.distance_to(b)<25:
		return
	var u := a.direction_to(b)
	draw_line(a,b-u*11,color,3,true)
	for i in [-1,1]:
		draw_line(b-u*11,b-u.rotated(i*.5)*13-u*11,color,3,true)

func _chip(p: Vector2, uid: int, active: bool) -> void:
	draw_circle(p,18,DARK,true,-1,true)
	draw_circle(p,15,GOLD if active else CLOUD,true,-1,true)
	_txt(p+Vector2(0,7),str(s.players.get(uid,{}).get("number",uid%10)),20,DARK,true)

func _pitch_ui() -> void:
	var demo := duel.scenario<Duel.FREE
	var show_menu := d.state in [Drill.READY,Drill.SELECT]
	if show_menu:
		var p := Vector2(right.x-395 if d.batting and not duel.row.left else left.x,left.y+245)
		_panel(Rect2(p,Vector2(395,414)),DARK,13)
		_txt(p+Vector2(25,46),"平分再攻" if s.score[0]==s.score[1] else "一分落后",32)
		_txt(p+Vector2(270,43),"末局攻防",20,LIGHT)
		var slots := d.state==Drill.SELECT
		for i in (3 if slots else 4):
			var y := 69+i*62
			var label: String = Pitch.LABELS[Duel.SLOTS[i]] if slots else TITLE[i]
			if slots:
				label += "     %.0f km/h"%(Pitch.RATIOS[Duel.SLOTS[i]]*151)
			_btn(p+Vector2(20,y),355,54,"s%d"%i,key(str(i+1),["←","↑","→","↓"][i])+"      "+label,i==(d.kind if slots else duel.scenario),23)
		var hint: String = ["接稳后，送风间回本垒","抢本垒，提防二垒封杀","抓住偏高直球的下缘","自己瞄准，自己决定何时出棒"][duel.scenario]
		if not d.batting:
			hint = "选好球种，再瞄准投球" if slots else "击球后，提前选定回传目标"
		_txt(p+Vector2(197,344),hint,20,GOLD,true)
		_txt(p+Vector2(197,383),"前两球采用固定投打，击后接管" if demo else "电脑依据已观察的球路与挥棒应对",18,SUB,true)
		_btn(Vector2(mid-143,bottom-143),286,62,"enter",key("Enter","A")+("    开始攻防" if demo else "    开始打席" if d.batting else "    选定球种"),false,24,true)
		_btn(Vector2(mid-143,bottom-68),286,52,"switch",key("V","Y")+"    切换攻守",false,21)
		_btn(Vector2(left.x,bottom-52),193,52,"leave","F3    训练场",false,20)
		if not demo:
			_btn(Vector2(left.x+208,bottom-52),193,52,"menu",key("退格","B")+"    返回选题",false,20)
	if d.resolved:
		var call: String = CALL.get(d.ruling.get("call",""),"")
		_tag(Vector2(mid,bottom-94),call+"     "+Pitch.LABELS[d.pitch.kind]+"   %.0f km/h"%(d.pitch.launch.length()*3.6),GOLD,25)
	elif demo and hot:
		_tag(Vector2(mid,bottom-61),"第一球    观察外角低球" if duel.first else "第二球    "+TITLE[duel.scenario]+"   ·   击球后接管",GOLD,23)
	elif not demo and not show_menu:
		if d.batting:
			if hot:
				_timing()
			_batting()
		else:
			if not hot:
				_pitch_panel()
			if hot:
				_tag(Vector2(mid,bottom-46),Pitch.LABELS[d.pitch.kind]+"    %.1f km/h"%(d.pitch.launch.length()*3.6),GOLD)
			else:
				_throwing()
	var point := Vector2(left.x,bottom-172 if show_menu else bottom-94)
	_panel(Rect2(point,Vector2(323,92)),INK)
	_txt(point+Vector2(19,37),"%d 棒   %s    %s打   ·   集中 %d"%[play.runners.batter%10,duel.row.name,"左" if duel.row.left else "右",s.focus[1]],22)
	_txt(point+Vector2(19,73),"投手   黑崎    %d 球    体力 %.0f%%"%[s.pitch_count[0],s.stamina[0]*100/90.4],19,FOAM)

func _field() -> void:
	var flow := play.throws
	var active := flow.owner if flow.owner else int(flow.leg.get("receiver",play.field.primary))
	for m in play.field.men.values():
		var p: Vector3 = m.pos+Vector3.UP*.065
		if game.camera.is_position_behind(p):
			continue
		var center := _screen(p)
		var radius := clampf(center.distance_to(_screen(p+Vector3.RIGHT)),13,67)
		if m.id==active:
			_ellipse(center,Vector2(radius,radius*.48),GOLD,3)
			if not game.close_home and not play.field.acrobat and Rect2(left+Vector2(75,115),size-left*2-Vector2(150,247)).has_point(center):
				_tag(center-Vector2(0,radius*.8+66),ROLE[m.role]+"  "+s.players[m.id].name,GOLD,18)
		elif m.task in ["relay","cover","back"]:
			for j in 8:
				var a := Vector2.RIGHT.rotated(j*PI/4)*radius
				var b := a.rotated(.48)
				draw_line(center+a*Vector2(1,.48),center+b*Vector2(1,.48),Color("c3ffffc0"),2,true)
	for m in play.runners.men.values():
		if m.status!="on" or m.origin==0 or game.camera.is_position_behind(m.pos):
			continue
		var center := _screen(m.pos)
		if center.y>bottom-80 or center.x<left.x or center.x>right.x:
			continue
		var note: String = "等接球" if play.runners.locked else "强迫进垒" if m.forced else m.risk
		if game.close_home and m.to==4:
			note = "冲本垒"
		var tint := GOLD if m.origin==play.runners.selected else LIGHT
		_tag(_screen(m.pos+Vector3.UP*2.3)-Vector2(0,33),s.players[m.id].name+"  "+note,tint,18)
	var point := _screen(play.ball)
	if play.ball.y>1.4 and not play.acquired:
		var ground := _screen(Defense.flat(play.ball))
		draw_dashed_line(ground,point,Color("fff5ceaa"),1.6,7)
		_ellipse(ground,Vector2(13,6),GOLD,2)
	var trail: PackedVector3Array = game.trail
	for i in range(1,trail.size()):
		draw_line(_screen(trail[i-1]),_screen(trail[i]),Color(1,.90,.53,i*.062),1+i*.36,true)
	_track_hit()

func _field_key(id: String) -> String:
	return {"base1":key("D","→"),"base2":key("W","↑"),"base3":key("A","←"),
		"base4":key("S","↓"),"advance":key("E","RB"),"return":key("Q","LB"),"all":key("R","Y")}[id]

func _live_keys() -> void:
	var flow := play.throws
	if play.result.get("popup_possible",false):
		_tag(Vector2(mid,left.y+115),"可能内野高飞",GOLD)
	var note := ""
	var p := Vector2(mid-475,bottom-71)
	_panel(Rect2(p,Vector2(950,71)),DARK)
	if d.batting:
		var runners := play.runners
		note = "全体跑者" if runners.selected<0 else "已选  "+BASE[runners.selected]+"跑者"
		for m in runners.men.values():
			if m.origin==runners.selected:
				if m.status!="on":
					note = s.players[m.id].name+("   已出局" if m.status=="out" else "   已触本垒")
					continue
				note = "已选  "+s.players[m.id].name+"    "+("等接球" if runners.locked and m.origin else m.risk)
				if m.queued:
					note += "    已预选进垒"
		_txt(p+Vector2(24,45)," / ".join([_field_key("base1"),_field_key("base2"),_field_key("base3"),_field_key("base4")])+"   选一、二、三垒跑者 / 击跑员",21)
		for i in 3:
			_btn(p+Vector2(466+158*i,10),147,51,["advance","return","all"][i],_field_key(["advance","return","all"][i])+["   进垒","   退回","   全选"][i],false,21,i==0)
		if runners.locked and play.runners.men.has(11) and play.runners.men[11].origin==3 and not play.runners.men[11].queued:
			_tag(Vector2(mid,left.y+34),_field_key("base3")+" 选风间，"+_field_key("advance")+" 预选进垒",CLOUD,21)
	else:
		var pick := flow.request if flow.request else flow.target
		note = "推荐传"+BASE[flow.suggestion] if flow.suggestion else "观察跑者"
		if pick:
			note = ("预选" if flow.request else "传向")+BASE[pick]+"    接应  "+s.players[play.field.cover[pick]].name
		_txt(p+Vector2(27,44),"选择回传目标",23)
		for i in 4:
			_btn(p+Vector2(202+185*i,10),172,51,"base%d"%(i+1),_field_key("base%d"%(i+1))+"    "+BASE[i+1],pick==i+1,21)
	if play.result.caught:
		note = "接杀    "+note
	_tag(Vector2(mid,bottom-108),note,GOLD,21)

func _explain() -> Array:
	var r := d.ruling
	var title: String = CALL.get(r.get("call",""),"本球结束")
	var detail := ""
	if r.status!="committed":
		return ["本球重置","未能完成记录，请重新开球"]
	if r.call=="home_run":
		return ["再见全垒打" if r.walkoff else "全垒打","球在落地前越过外墙，%d 人得分"%r.scorers.size()]
	if r.sac_fly:
		return ["高飞牺牲打",_fly_reason()]
	if r.double_play and r.outs[-1].kind=="before_first":
		return ["双杀  ·  第三出局","击跑员未到一垒，本球不计分"]
	if not r.outs.is_empty() and r.outs[-1].kind=="tag":
		return ["接杀后触杀" if r.caught else "触杀出局","持球手先触到离垒的跑者"]
	if r.caught:
		detail = "飞球落地前接稳，垒上跑者可以再起跑"
	elif r.call=="fair":
		title = "安全上垒" if r.hit else "封杀出局" if r.outs.size() else "野手选择"
		detail = "%d 人得分    形成 %d 个出局"%[r.scorers.size(),r.outs.size()]
	elif r.call=="foul":
		detail = "仍是两好" if r.strikes==2 else "回到原垒，打席继续"
	else:
		detail = "%s     %.1f km/h     球心高度 %.0f cm"%[Pitch.LABELS[d.pitch.kind],d.pitch.launch.length()*3.6,d.pitch.actual.y*100]
	return [title,detail]

func _fly_reason() -> String:
	var run_at: float = d.ruling.pending[0].time
	for e in play.trace:
		if e.type=="control" and e.actor==play.field.positions.C and e.time>run_at:
			return "接稳后起跑，比捕手接到回传早 %.2f 秒触本垒"%(e.time-run_at)
	return "接稳后起跑，回传未能阻止得分"

func _outcome_card() -> void:
	var p := Vector2(mid-371,bottom-252)
	var result := _explain()
	_panel(Rect2(p,Vector2(742,252)),DARK,15)
	_txt(p+Vector2(28,53),result[0],34,GOLD)
	_txt(p+Vector2(515,51),("终场" if s.finished else "继续")+"    白岬 %d – %d 青汐"%s.score,21)
	_txt(p+Vector2(30,97),result[1],24)
	var detail := "本局面第 %d 球"%s.pitch_count[0]
	if d.path:
		detail = "初速  %.1f m/s      仰角  %.1f°      方向  %+.1f°"%[d.swing.exit_speed,d.swing.elevation,d.swing.spray]
		if play.first_touch>0:
			detail += "      接球  %.2f s"%play.first_touch
	_txt(p+Vector2(30,138),detail,20,SUB)
	var free := duel.scenario==Duel.FREE and not s.finished
	_btn(p+Vector2(24,169),239,58,"enter",key("Enter","A")+("   下一球" if free else "   再试一次"),false,21,true)
	if not s.finished and not free:
		_btn(p+Vector2(278,169),204,58,"continue",key("N","X")+"   接着打",true)
	else:
		_btn(p+Vector2(278,169),204,58,"menu",key("退格","B")+"   选题",true)
	_btn(p+Vector2(495,169),220,58,"book",key("Tab","View")+"   记分簿")

func _history() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("06182385"))
	var p := size*.5-Vector2(455,309)
	_panel(Rect2(p,Vector2(910,618)),DARK,15)
	_txt(p+Vector2(43,65),"三局下半    /    记分簿",33)
	var rows := duel.ump.book.history()
	var xs := [48,141,252,382,538,690]
	for i in 6:
		_txt(p+Vector2(xs[i],119),["投球","打者","球种","球速","结果","比分"][i],21,LIGHT)
	var y := 172
	for row in rows.slice(maxi(0,rows.size()-8)):
		var i := 0
		for cell in [str(row.pitch),row.batter_name,Pitch.LABELS[row.kind],"%.1f km/h"%(row.speed*3.6),CALL.get(row.call,row.call),"%d – %d"%row.after.score]:
			_txt(p+Vector2(xs[i],y),cell,21)
			i += 1
		y += 43
	if not rows.size():
		_txt(p+Vector2(45,178),"尚无已判定的投球",21,SUB)
	_btn(p+Vector2(295,527),320,58,"book",key("Tab","View")+"    返回球场",true)

func _pause_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("06182385"))
	var p := size*.5-Vector2(214,199)
	_panel(Rect2(p,Vector2(428,398)),DARK)
	_txt(p+Vector2(214,66),"攻防暂停",31,CLOUD,true)
	for i in 4:
		_btn(p+Vector2(39,95+73*i),350,58,["resume","menu","mute","leave"][i],
			[key("Esc","Menu")+"    继续","重选局面","音效    "+("关" if game.fx.muted else "开"),"F3    返回训练场"][i],false,22,i==0)
