## F5. Away team first. Only starting facts are scripted, never plate outcomes.
extends RefCounted
const State = preload("res://rules/match_state.gd")
const Roster = preload("res://simulation/roster.gd")
const TITLES := ["忍住这一球","送他回来","多看一垒","王牌只剩三球","再见之夏"]
const GOALS := ["在这个打席赢下比赛","半局结束前追平或反超","守住这个半局，不失分","三球内拿到第三个出局，守住领先","打赢这场淘汰赛，平分打延长"]
const SCENES := ["三局下    1 – 1    两出局满垒    3 坏 2 好","三局下    2 – 1    一出局    一、三垒有人",
	"三局上    0 – 0    一出局    一、三垒有人","九局上    2 – 3    两出局    二垒有人    1 好",
	"九局下    4 – 2    两出局满垒    3 坏 2 好"]
const LINES := ["白石    「看他的手。球要是掉下去，就让它过去。」","夏野    「风间，听到手套响就跑。我来把你送回来。」",
	"白石    「林川，先看三垒。还有一个出局可以换。」","林川    「白石，再给我比一次那个暗号。」",
	"宫泽    「广播里念到我的名字了。让我再听一会儿。」"]
const SEEDS := [51813,75212,81752,91034,12742]
const WEATHER := [0,1,3,2,1]
const SCORES := [[1,1],[2,1],[0,0],[2,3],[4,2]]
const BASES := [[13,12,11],[13,0,11],[3,0,1],[0,5,0],[13,12,11]]

static func build(index: int, source: int) -> State:
	var n := 9 if index>=3 else 3
	var s := State.new("challenge-%d-%d"%[index,source],n,index==4)
	Roster.assign(s)
	s.inning = n
	s.side = 0 if index in [2,3] else 1
	s.score = SCORES[index].duplicate()
	s.bases = BASES[index].duplicate()
	s.lines = [s.score.duplicate()]
	for j in range(1,n):
		s.lines.append([0,null if j==n-1 and not s.side else 0])
	s.outs = 1 if index in [1,2] else 2
	s.cursor = [5 if index==3 else 3,3]
	if index in [0,4]:
		s.balls = 3
		s.strikes = 2
	if index==3:
		s.strikes = 1
		s.pitch_count = [101,112]
		s.stamina = [0.,5.]
	if index==4:
		s.pitch_count = [127,116]
		s.stamina = [0.,0.]
		# Pinch hit at four. The starting LF covers first if play continues.
		s.order[1][3] = 24
		s.players[24] = s.players[18].duplicate()
		s.players[24].merge({"name":"宫泽","position":"LF","contact":62,"power":59,"eye":76,"speed":48,"left":false},true)
		s.players[18].merge({"position":"1B","field":55,"arm":58},true)
	assert(s.validation_error()=="")
	return s

# Run exclusively after the umpire has committed. Empty means keep playing.
static func verdict(index: int, s: State, r: Dictionary) -> Dictionary:
	if index<0 or r.get("status")!="committed":
		return {}
	var passed := false
	var reason := ""
	match index:
		0:
			if not r.completed and not s.finished: return {}
			passed = s.winner==1
			reason = "本打席未能取胜" if not passed else "制胜分回到本垒"
		1:
			if not s.finished and s.score[1]<2: return {}
			passed = s.score[1]>=2
			reason = "追平分已回本垒" if passed else "半局结束，未能追平"
		2:
			if s.side==0 and s.score[0]==0: return {}
			passed = s.score[0]==0
			reason = "零失分换边" if passed else "客队已经得分"
		3:
			if s.side==0 and s.version<3 and s.score[0]<3 and not s.finished: return {}
			passed = s.finished and s.winner==1 and s.version<=3
			reason = "守住一分领先" if passed else "领先已被抹平" if s.score[0]>=3 else "三球用尽，未取得第三个出局"
		4:
			if not s.finished: return {}
			passed = s.winner==1
			reason = "代打满贯，再见胜利" if passed and r.call=="home_run" and r.scorers.size()==4 and r.before.batter==24 else "青汐晋级" if passed else "第三个出局，比赛结束"
	return {"pass":passed,"reason":reason,"ended":s.finished,"index":index,"pitches":s.version,
		"branch":r.call,"score":s.score.duplicate(),"innings":s.inning}
