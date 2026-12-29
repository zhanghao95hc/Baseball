## H3 replayable inputs used by both the viewer and headless tests.
## No expected scores or decisions are fed to the umpire.
extends RefCounted
const State = preload("res://rules/match_state.gd")
const E = preload("res://rules/events.gd")
const F = preload("res://field/dimensions.gd")
const TITLES := ["擦边好球","两好后界外","保送留垒","满垒保送","封杀解除",
	"双杀与得分","本垒竞速","牺牲飞球","垒前滚地","内野高飞",
	"少打半局","再见分数","平分与延长","第九棒轮转","弹出外墙"]
const VARIANTS := {1:["25.25 cm","25.26 cm"],7:["先到家","先触杀","同刻"],
	9:["滚出线","先碰垒包"],10:["漏接","接牢"],12:["四坏保送","越墙满贯"],13:["快速赛","淘汰赛"]}

static func field_state(no: int, variant := 0) -> State:
	var s := State.new("H3-R%02d-%d"%[no,variant],3,no==13 and variant==1)
	s.cursor = [3,3]
	match no:
		2: s.strikes = 2
		3,4:
			s.balls = 3
			s.bases = [0 if no==3 else 3,2,1]
		5,15: s.bases = [3,0,0]
		6:
			s.outs = 1
			s.bases = [3,0,1]
		7:
			s.outs = 2
			s.bases = [0,2,1]
		8:
			s.outs = 1
			s.bases = [0,0,1]
		10: s.bases = [3,2,0]
		11,12,13:
			s.inning = 3
			s.side = int(no!=11)
			s.score = [1,2] if no==11 else [2,2]
			s.lines = [s.score.duplicate(),[0,0],[0,null if no==11 else 0]]
			s.outs = 2
			s.strikes = 2 if no!=12 else 0
			if no==12:
				s.bases = [13,12,11]
				s.balls = 3
		14:
			s.cursor[0] = 8
			s.bases = [8,0,0]
			s.outs = 2
			s.strikes = 2
	return s

static func plate(x: float, y := .8, bounced := false) -> Dictionary:
	return E.at(.44,"plate",0,0,Vector3(x,y,F.FRONT),{"bounced":bounced})

static func hit(angle := 12.0, margin := -1.0) -> Dictionary:
	return E.at(.43,"contact",0,0,Vector3(0,.8,F.CONTACT),{"angle":angle,"infielder_margin":margin})

static func ground() -> Dictionary:
	return E.at(.60,"ground",0,0,Vector3(-1,0,-4))

static func glove(t: float, uid: int, pos := Vector3(0,.5,-25)) -> Dictionary:
	return E.at(t,"control",uid,0,pos)

static func settled(t: float) -> Dictionary:
	return E.at(t,"check")

static func foul() -> Array:
	return [hit(),E.at(1.25,"ground",0,0,Vector3(-29,0,-13))]

static func ball_out() -> Dictionary:
	return E.at(4.0,"wall",0,0,Vector3(0,5,-120))

static func pitch(events: Array, action := "normal") -> Dictionary:
	return {"action":action,"events":events}

static func inputs(no: int, variant := 0) -> Array:
	match no:
		1: return [pitch([plate(.2525 if variant==0 else .2526)],"take")]
		2: return [pitch(foul()),pitch(foul(),"power"),pitch(foul(),"bunt")]
		3,4: return [pitch([plate(.38)],"take")]
		5:
			return [pitch([hit(),ground(),E.at(.75,"leave",3),glove(1.53,14,F.FIRST),
				E.at(1.54,"step",14,1),E.at(1.75,"throw",14,2),glove(2.66,12,F.SECOND),
				E.at(2.67,"step",12,2),E.at(2.84,"tag",12,3),settled(3.44)])]
		6:
			return [pitch([hit(),ground(),glove(1.25,17),E.at(1.47,"throw",17,2),
				glove(2.15,12,F.SECOND),E.at(2.16,"step",12,2),E.at(2.40,"throw",12,1),
				E.at(3.40,"arrive",1,4),glove(3.66,14,F.FIRST),E.at(3.67,"step",14,1)])]
		7:
			var home := 4.2 if variant==1 else 4.1
			var tag := 4.2 if variant==0 else 4.1
			return [pitch([hit(),ground(),E.at(.71,"leave",1),E.at(.72,"leave",2),
				glove(2.3,11),E.at(2.6,"throw",11,3),E.at(3.93,"arrive",4,1),
				glove(4.02,16,F.THIRD),E.at(home,"arrive",1,4),E.at(tag,"tag",16,2)])]
		8:
			return [pitch([hit(38),E.at(3.2,"deflect",11,0,Vector3(0,1,-86)),E.at(3.21,"leave",1),
				glove(3.28,11,Vector3(0,1,-86)),E.at(3.45,"throw",11,4),
				E.at(6.6,"arrive",1,4),glove(6.8,13,Vector3.ZERO),settled(7.4)])]
		9:
			var outside := Vector3(-18,0,-16)
			if variant==0:
				return [pitch([hit(),ground(),E.at(1.3,"stop",0,0,outside)])]
			return [pitch([hit(),ground(),E.at(1.45,"bag",0,3,F.THIRD),
				glove(1.9,16,Vector3(-23,0,-21)),E.at(3.8,"arrive",4,1),settled(4.4)])]
		10:
			var point := Vector3(-5,1,-23)
			var events := [hit(52,.50)]
			if variant==0:
				events.append(E.at(2.9,"ground",0,0,point-Vector3.UP))
			events.append(glove(3.1,17,point))
			events.append(settled(3.7))
			return [pitch(events)]
		11,13,14: return [pitch([plate(0)],"take")]
		12: return [pitch([plate(.43)],"take")] if variant==0 else [pitch([hit(28),ball_out()],"power")]
		15: return [pitch([hit(24),E.at(3.5,"ground",0,0,Vector3(0,0,-106)),ball_out()])]
	return []
