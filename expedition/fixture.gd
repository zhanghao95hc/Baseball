## C5 / F6. The same live match and dead-ball substitutions as the school.
## Only the format, opening stamina and end-of-game receipt differ.
extends "res://career/fixture.gd"

func _format_game() -> State:
	return State.new(season.season_id(),3,true)

func _initial_energy(uid: int) -> float:
	return season.d.energy.get(uid,Year.stamina(season.player(uid)))

func _story_signal() -> void:
	signal_text = ""
	var s := match_state
	if s.batter()==24 and talents.debut: signal_text = "代打  ·  宫泽"
	elif s.inning>3 and s.outs==0 and s.bases[1] and ruling.get("before",{}).get("side")!=s.side:
		signal_text = "延长赛    "+s.players[s.bases[1]].name+" 从二垒起跑"

func _observe_pitch() -> void:
	pass # No story or career credit for an expedition.

func receipt() -> Dictionary:
	var s := match_state
	if not s.finished or s.winner not in [0,1]: return {}
	var remaining := {}
	for uid in season.d.energy: remaining[uid] = float(rest[uid])
	var counts := [0,0,0,0,0,0,0]
	for pitch in ump.book.history():
		if pitch.side==1: counts[pitch.kind]+=1
	return {"id":s.game_id,"finished":true,"rival":visitors.rival,"score":s.score.duplicate(),
		"won":s.winner==1,"rest":remaining,"counts":counts,"total":s.version,"lines":s.lines.duplicate(true),
		"order":season.d.order.duplicate(),"roles":season.d.roles.duplicate()}
