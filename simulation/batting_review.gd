## A3 / B2-B3 / C6. Index only completed quick-game pitches. No call to the
## simulation, no RNG, and no projected fielding outcome from the trajectory.
extends RefCounted
const Book = preload("res://rules/scorebook.gd")
const Zone = preload("res://rules/zone.gd")
const Swing = preload("res://simulation/swing.gd")
const ACTION := {"take":"看球","normal":"普通","power":"强挥","bunt":"短打"}
const HIGH_ANGLE := 35.0 # Reporting bin only. Not the infield fly rule.
var rows := [[],[]]
var summary := []
var selection := [0,0]
var side: int

func _init(book: Book, recorded: Array, player_side: int) -> void:
	side = player_side
	for team in book.teams:
		summary.append({"pa":team.PA,"ab":team.AB,"hits":team.H,"average":Book.average(team),
			"offered":0,"contact":0,"high":0,"chase":0,"outside":0})
	for e in book.history():
		var swing: Swing = recorded[e.pitch-1].tape.swing
		var inside := Zone.contains(e.location)
		var offered := swing.mode!=Swing.TAKE
		var stats: Dictionary = summary[e.side]
		stats.offered += int(offered)
		stats.contact += int(swing.hit)
		stats.high += int(swing.hit and swing.elevation>=HIGH_ANGLE)
		stats.outside += int(not inside)
		stats.chase += int(offered and not inside)
		var line: Array = rows[e.side]
		var first := line.size()
		# A caught stealing can end a half before the batter finishes his PA.
		if line.size() and line.back().entry.plate==e.plate and line.back().entry.before.inning==e.before.inning:
			first = line.back().first
		line.append({"entry":e,"first":first,"swing":swing,"inside":inside})
		# Open at the last swing, or the last take if this team never swung.
		if offered or stats.offered==0:
			selection[e.side] = line.size()-1

func current() -> Dictionary:
	return rows[side][selection[side]]

func move(by: int, whole_plate := false) -> void:
	var list: Array = rows[side]
	var index: int = selection[side]
	var first: int = list[index].first
	for i in list.size():
		index = posmod(index+by,list.size())
		if not whole_plate or list[index].first!=first:
			selection[side] = list[index].first if whole_plate else index
			return

static func outcome(e: Dictionary, fallback: String) -> String:
	if e.call=="home_run": return "全垒打"
	if e.sac_fly: return "牺牲飞球"
	if e.sac_bunt: return "牺牲触击"
	if e.hit: return "安打＋出局" if e.outs.size() else "安打"
	if e.choice: return "野手选择"
	if e.call=="fair" and e.outs.size():
		if e.outs.size()>1: return "双杀"
		return "触杀出局" if e.outs[0].kind=="tag" else "封杀出局"
	return fallback

static func out_note(e: Dictionary) -> String:
	if e.outs.is_empty(): return ""
	var last: Dictionary = e.outs.back()
	var who := "击跑员" if last.id==e.batter else "垒上跑者"
	if last.kind=="tag":
		if e.hit and last.id==e.batter:
			return "安打有效，击跑员继续进垒时被触杀。"
		return who+"被触杀。"
	if last.kind in ["force","before_first"]:
		return who+"被封杀。"
	return ""

static func timing(w: Swing) -> String:
	if w.mode==Swing.TAKE: return "未出棒"
	if w.mode==Swing.BUNT: return "就位及时" if w.in_time else "就位太晚"
	if absf(w.delta_ms)<.5: return "正好"
	return ("早" if w.delta_ms<0 else "晚")+" %.0f 毫秒"%absf(w.delta_ms)

static func advice(row: Dictionary) -> String:
	var w: Swing = row.swing
	var e: Dictionary = row.entry
	if w.mode==Swing.TAKE:
		if not row.inside: return "这球出了好球区，继续耐心选球。"
		return "两好后遇到这种球，试着用普通棒保护。" if e.before.strikes==2 else "这球进了好球区，可以练一次普通挥棒。"
	if w.mode==Swing.BUNT:
		if not w.in_time: return "再早一点举棒，至少提前 90 毫秒就位。"
		if e.call=="strikeout" and w.hit: return "两好后短打界外也会三振，试试普通棒。"
		return "短打瞄准空当，留意跑者有没有推进。" if w.hit else "保持举棒，把准星移向球心。"
	if not w.hit and not row.inside: return "这球在好球区外，下一次试着放过。"
	if not w.in_time:
		return "出棒晚了，试着提前按下挥棒。" if w.delta_ms>0 else "出棒早了，让球再飞一会儿。"
	if not w.on_target:
		if absf(w.diff.x)>absf(w.diff.y)*1.8:
			return "准星偏左，往一垒侧移。" if w.diff.x>0 else "准星偏右，往三垒侧移。"
		return "准星偏低，抬高一点再试。" if w.diff.y>0 else "准星偏高，压低一点再试。"
	if e.call=="home_run": return "记住这次的节奏和击球位置，再来一次。"
	if e.call=="foul" and e.before.strikes==2: return "普通挥棒或强挥界外，仍是两好。"
	if w.elevation>=HIGH_ANGLE: return "击在球的下方，抬高准星能压低仰角。"
	if w.elevation<0: return "击在球的上方，稍微下移准星能抬高球。"
	if absf(w.delta_ms)>25:
		return "试着早点出棒，让球更靠近中路。" if w.delta_ms>0 else "稍晚一点出棒，试试把球送往中路。"
	if w.barrel(): return "这次打到了棒芯，保持这个节奏。"
	return "已经碰到球了，试着让准星更靠近球心。"
