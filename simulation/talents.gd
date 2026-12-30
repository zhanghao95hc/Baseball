## E3/E4. Conditions refer to the player actually in the batting order.
extends RefCounted
const NAMES := {"last":"最后一球","hero":"逆境英雄","guard":"绝对守护","ace":"王牌意志","summer":"再见之夏"}
const HELP := {"last":"下一球误差圈缩小 25%","hero":"本打席击球范围扩大 12%","guard":"下一次守备起步提前 0.08 秒",
	"ace":"三球内免除疲劳降速，仍消耗体力","summer":"本打席挥棒时机放宽 10 毫秒"}
var enabled := false
var awakenings := true
# Null in P5. A career explicitly lists the stories completed in this run.
var unlocked = null
var spent := [false,false]
var active := ["",""]
var remaining := [0,0]
var wind_used := false
var debut := false

func options(s, side: int) -> Array:
	var list := []
	if not enabled or not awakenings or spent[side]:
		return list
	var final: bool = s.inning>=s.innings
	if s.side==side:
		if s.batter()==14 and final and s.score[side]<s.score[1-side]:
			list.append("hero")
		if s.batter()==24 and s.elimination and final:
			list.append("summer")
	else:
		var pitcher: int = s.fielder("P")
		if pitcher==19 and s.strikes==2:
			list.append("last")
		if pitcher==6 and s.players[6].name=="黑崎" and s.stamina[side]<.30*90.4:
			list.append("ace")
		var margin: int = s.score[side]-s.score[1-side]
		if s.fielder("CF")==11 and margin>0 and margin<=3-s.bases.count(0):
			list.append("guard")
	if unlocked!=null:
		list = list.filter(func(key): return key in unlocked)
	return list

func awaken(s, side: int, key: String) -> bool:
	if key not in options(s,side):
		return false
	spent[side] = true
	active[side] = key
	remaining[side] = 3 if key=="ace" else 1
	return true

func pitching(s, power: float) -> Dictionary:
	var fx := {}
	if enabled:
		var owner: int = s.fielder("P")
		if owner==19 and not s.bases.has(0):
			fx.radius = .84
		if owner==6 and s.players[6].name=="黑崎" and power>.9:
			fx.speed = 3.
			fx.effort = 1.25
		match active[1-s.side]:
			"last": fx.radius = .75
			"ace": fx.fresh = true
	return fx

func hitting(s, action: int) -> Dictionary:
	var fx := {}
	if enabled:
		if s.batter()==14 and s.score[s.side]<s.score[1-s.side]:
			fx.drive = 1.5
		if debut and s.batter()==24 and action==1:
			fx.timing = 8.
		match active[s.side]:
			"summer": fx.timing = 10.
			"hero": fx.axes = 1.12
	return fx

func describe(s, memory: Array) -> String:
	if not enabled: return ""
	var tags := PackedStringArray()
	if s.fielder("P")==19 and not s.bases.has(0): tags.append("林川 · 满垒控球")
	if s.batter()==14 and s.score[s.side]<s.score[1-s.side]: tags.append("夏野 · 逆风长打")
	if s.batter()==24 and debut: tags.append("宫泽 · 板凳上的一棒")
	if s.fielder("P")==6 and s.players[6].name=="黑崎": tags.append("黑崎 · 力度超 90% 触发玻璃王牌")
	if s.fielder("CF")==11 and not wind_used: tags.append("风间 · 追风待命")
	if 13 in s.order[s.side] and memory.size()>=2:
		var count := 0
		for i in memory:
			if i.get("kind")!=memory[0].get("kind") or i.group!=memory[0].group: break
			count += 1
		if count>=2:
			var label: String = preload("res://simulation/pitch.gd").LABELS[memory[0].kind]
			tags.append("白石 · 上 %d 球均为%s%s"%[count,["内角","中路","外角"][int(memory[0].group.right(1))],label])
	for i in 2:
		if active[i]!="":
			tags.append(NAMES[active[i]]+(" × %d"%remaining[i] if active[i]=="ace" else ""))
	return "    /    ".join(tags)

func finish(r: Dictionary, hit: bool) -> void:
	var side: int = r.before.side
	if r.before.batter==24 and r.completed:
		debut = false
	for i in 2:
		match active[i]:
			"hero","summer":
				if i==side and (r.completed or r.after.side!=side): remaining[i] = 0
			"last","ace":
				if i!=side: remaining[i] -= 1
			"guard":
				if i!=side and hit: remaining[i] = 0
		if remaining[i]==0:
			active[i] = ""
