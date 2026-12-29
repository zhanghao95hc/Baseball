## Read-only presentation of the adjudicated prefixes, never a second scoring pass.
extends RefCounted
const U = preload("res://rules/umpire.gd")
const Examples = preload("res://rules/examples.gd")
const E = preload("res://rules/events.gd")
const BASE := ["本垒","一垒","二垒","三垒","本垒"]
const TEAM := ["白岬工业","青汐高中"]
const OUT := {"before_first":"一垒前出局","force":"封杀","tag":"触杀","catch":"接杀",
	"retouch":"回垒出局","popup":"内野高飞","strikeout":"三振"}
var no: int
var variant: int
var options: Array
var frames := []
var players: Dictionary
var pre: Dictionary
var final: Dictionary

func load_case(index: int, branch := 0) -> void:
	no = index
	options = Examples.VARIANTS.get(index,[])
	variant = posmod(branch,maxi(1,options.size()))
	var s := Examples.field_state(index,variant)
	var u := U.new(s)
	pre = s.snapshot()
	players = s.players
	frames = [{"event":{},"label":"投前局面","state":pre,"stats":u.book.teams[pre.side].duplicate(),"ruling":{},"outs":[],"pitch":1}]
	for spec in Examples.inputs(index,variant):
		var p := u.ticket(spec.action,{"speed":140/3.6,"streams":{"pitch":73}})
		var outs := []
		for e in E.normalize(spec.events):
			var r := u.submit(p,[e])
			var label := describe(e,r,spec.action)
			if r.outs.size()>outs.size():
				var out: Dictionary = r.outs.back()
				var extra := {"kind":out.kind,"id":out.id,"target":e.target if e.type=="step" else 0}
				outs.append(extra)
				label = name_of(out.id)+"   "+OUT[out.kind]
			if r.status=="committed" and r.call in ["walk","called_strike","ball","foul","home_run","ground_double"]:
				label = name_of(pre.batter)+"   "+verdict(r)[0]
			frames.append({"event":e,"label":label,"state":s.snapshot(),"ruling":r,
				"pitch":p.number,"outs":outs.duplicate(true),"stats":u.book.teams[pre.side].duplicate()})
			if r.status=="committed":
				break
	final = frames.back().ruling

func name_of(uid: int) -> String:
	return players[uid].name if players.has(uid) else ""

func describe(e: Dictionary, r: Dictionary, action: String) -> String:
	match e.type:
		"contact": return "短打触球" if action=="bunt" else "强力击球" if action=="power" else "挥棒击球"
		"ground": return "球落地"
		"control": return name_of(e.actor)+"   控球"
		"deflect": return name_of(e.actor)+"   首次触球"
		"throw": return name_of(e.actor)+"   传"+BASE[e.target]
		"leave": return name_of(e.actor)+"   离垒"
		"arrive": return name_of(e.actor)+"   踏上"+BASE[e.target]
		"step": return name_of(e.actor)+"   踩"+BASE[e.target]+(" · 无效" if not r.notes.is_empty() and r.notes[-1].kind=="no_force" else "")
		"check": return "收球 · 提交判定"
		"bag": return "碰"+BASE[e.target]+"垒包"
		"stop": return "球停下"
	return "投球过板"

func verdict(r: Dictionary) -> Array:
	if r.is_empty():
		return ["投前局面","点击播放或逐步查看本球事件。"]
	if r.status=="live":
		if r.pending.size()>0:
			return ["%d 分待确认"%r.pending.size(),"跑者已触本垒。等待本球结束后再确认得分。"]
		if r.popup_possible:
			return ["可能内野高飞","先确认界内外，再决定打者是否自动出局。"]
		if r.outs.size()>0:
			if r.notes.size()>0 and r.notes[-1].kind=="no_force":
				return ["封杀已解除","击跑员先在一垒出局，此时必须持球触杀跑者。"]
			return [OUT[r.outs[-1].kind],"球仍在场内，继续观察跑者和守方。"]
		return ["界内活球","还需确认跑者去向和守方控球。"] if r.fair else ["判定中","等待首次触球、接牢、静止或越过垒包。"]
	var runs: int = r.scorers.size()
	match r.call:
		"called_strike": return ["好球","球体与好球区相交，擦线也计好球。"]
		"ball": return ["坏球","打者未挥棒，球体没有擦到好球区。"]
		"foul": return ["界外球","已有两好，普通或强力界外仍是两好。" if r.reason=="still_two" else "球在垒前滚出白线并停住，跑者回原垒。"]
		"walk":
			if r.walkoff: return ["再见保送","满垒四坏完成强迫进垒，主队取得制胜分。"]
			return ["四坏保送","连续占垒，三垒跑者被迫回本垒得分。" if runs else "一垒原本空着，二、三垒跑者无需前进。"]
		"strikeout":
			if r.reason=="bunt_foul": return ["短打三振","两好球后短打界外，打者出局并换棒。"]
			if r.after.lines[-1][1]==-1: return ["主队获胜","上半局结束时主队已领先，下半局记 ×。"]
			if r.finished: return ["平局终场","快速赛规定局数结束，双方同分。"]
			if r.after.inning>r.after.innings: return ["进入延长局","上一棒自动站上二垒，不消耗打席或投球。"]
			return ["三振换边","第九棒完成打席，下次进攻从第一棒开始。"]
		"home_run": return ["再见满贯" if r.walkoff else "全垒打","越墙全垒打计全部 %d 分，依次确认跑者和击跑员。"%runs]
		"ground_double": return ["场地二垒打","球先落地再弹出墙外，按投球时垒位各进两垒。"]
	if r.popup: return ["内野高飞","打者只记一次出局，跑者可留垒。"]
	if r.sac_fly: return ["牺牲飞球","从守方第一次碰球起即可起跑，合法得分。"]
	if r.double_play:
		return ["双杀 · 本球无分","第三出局发生在击跑员到达一垒前，待计分作废。"] if not r.pending.is_empty() else ["触杀出局","先踩一垒解除强迫，二垒只踩垒无效，触杀成立。"]
	if r.outs.size()>0 and r.outs[-1].kind=="tag":
		return ["得分有效","回本垒严格早于第三出局，计 1 分。"] if runs else ["本球无分","跑者没有早于第三出局回到本垒，同刻也不计分。"]
	return ["界内 · 安打","球先碰垒包，之后滚出白线仍为界内。"]
