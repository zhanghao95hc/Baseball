## F4. Events and the ending refer to school IDs, never shirt numbers.
extends "res://career/team.gd"
const YEAR_NAMES := ["第一学年","第二学年","第三学年"]
const PAIR_GOALS := ["再合练一次","一起打正式赛"]

static func year_name(n: int) -> String:
	return YEAR_NAMES[n-1]

func day() -> int:
	return (d.year-1)*24+d.turn

func season(n: int) -> Dictionary:
	return d if n==d.year else d.history[n-1]

func find_game(id: String) -> Dictionary:
	for school in d.history+[d]:
		for log in school.games:
			if log.id==id: return log
	return {}

func post(code: String, priority: int, ids: Array, title: String, text: String, note: String, deadline: int, game := "") -> void:
	var key := "%d/%d/%s"%[d.year,d.turn,code]
	var row := {"id":key,"year":d.year,"day":day(),"code":code,"priority":priority,"players":ids.duplicate(),
		"title":title,"text":text,"note":note,"until":24*(d.year-1)+deadline,"game":game}
	# Most recent day first. On the same day the highest priority story
	# owns the long scene. Other messages stay accessible as notes.
	var pos := 0
	while pos<d.events.size() and d.events[pos].day==day() and d.events[pos].priority<=priority:
		pos+=1
	d.events.insert(pos,row)

func long_story(index: int) -> bool:
	var row: Dictionary = d.events[index]
	return day()<=row.until and (index==0 or d.events[index-1].day!=row.day)

func mark_read(index: int) -> void:
	if index not in range(d.events.size()): return
	var key: String = d.events[index].id
	if d.read_index.has(key): return
	d.read_index[key] = true
	d.serial += 1

func pair_progress(a: int,b: int,key: String,prior: int,amount: int) -> void:
	if amount==1 and d.first_pair.is_empty(): d.first_pair = [a,b]
	if d.targets.has(key) and d.targets[key].get("kind",-1)==amount-1:
		d.targets[key].done = true
	var names: String = player(a).name+" 和 "+player(b).name
	for mark in [3,6,9]:
		if prior>=mark or d.pairs[key]<mark: continue
		var code := "pair%d/"%mark+key
		match mark:
			3: post(code,2,[a,b],names+"的加练","「还有几球？」  「十球。你不看表的话，还能多十球。」",names+"约好下次留场加练。",mini(24,d.turn+3))
			6:
				d.targets[key] = {"kind":-1,"done":false}
				post(code,2,[a,b],names+"的约定","「等到了明年，我们还能站在一块儿吗？」  「那就先把今天的约定写下来。」","这两个人在训练本上留了一行空白。",24)
			9:
				d.photos[key] = [a,b]
				post(code,2,[a,b],"合影  /  "+names,"「往左边挪挪。把后面的本垒也拍进去。」","照片洗好了，毕业相册里给它留了位置。",24)

func pair_key(row: Dictionary) -> String:
	return row.code.trim_prefix("pair6/") if row.code.begins_with("pair6/") else ""

func can_promise(row: Dictionary) -> bool:
	var key := pair_key(row)
	return d.targets.has(key) and d.targets[key].kind<0 and row.until>=day() and d.phase!="closed" and row.players.all(func(id): return id in d.members)

func promise(index: int, kind: int) -> bool:
	if index not in range(d.events.size()) or kind not in [0,1]: return false
	var row: Dictionary = d.events[index]
	if not can_promise(row): return false
	d.targets[pair_key(row)].kind = kind
	d.serial += 1
	return true

func photo_friends(uid: int) -> Array:
	var ids := []
	for key in d.photos:
		var pair: Array = d.photos[key]
		if uid in pair: ids.append(pair[1] if pair[0]==uid else pair[0])
	return ids

func record_game(log: Dictionary, formal: bool) -> void:
	if d.first_run.is_empty() and log.score[0]+log.score[1]>0:
		d.first_run = {"game":log.id,"year":d.year,"title":log.title,"opponent":log.opponent,"side":log.get("first_side",-1),"run":log.get("first_scorer","")}
	if log.get("walkoff",false):
		d.last_walkoff = {"game":log.id,"year":d.year,"title":log.title,"opponent":log.opponent,"inning":log.lines.size(),
			"batter":log.walkoff_batter,"score":log.score}
	if not formal: return
	var title: String = log.title+"    对 "+log.opponent
	var record := "青汐 %d – %d %s"%[log.score[1],log.score[0],log.opponent]
	if (d.defeat or d.national==4) and 13 in d.members:
		if 19 not in log.appearances:
			post("bullpen",1,[13],"空牛棚","白石接住最后一颗练习球。旁边的投手板从下午起就没人动过。","林川今天没有上场。",mini(24,d.turn+2),log.id)
			return
		if 13 in log.appearances and log.get("last_pitches",[]).size():
			var question := "还记得今年第一颗不敢投的球吗？" if d.national==4 else "最后一球，你还想投什么？"
			var note := record+"。白石把那颗球圈在了记分簿上。"
			if d.national==4: note = "白石在冠军旗旁边写下：「"+question+"」"
			post("battery",1,[13,19],"白石的暗号本","白石把手套放在长凳上。「"+question+"」",note,mini(24,d.turn+2),log.id)
			return
	post("official",1,log.appearances.keys(),title,record+"。"+("收好这场的记分纸，明天还得来开门。" if d.defeat else "把这张记分纸夹进校史吧。" if d.national==4 else "明天照常集合。"),record,mini(24,d.turn+1),log.id)

func memorials() -> Array:
	var pages := []
	if not d.last_walkoff.is_empty():
		var e: Dictionary = d.last_walkoff
		pages.append({"title":"最后一次再见球","caption":year_name(e.year)+"    /    "+e.title,
			"body":"第 %d 局下半，%s站在打席上。青汐 %d – %d %s。"%[e.inning,e.batter,e.score[1],e.score[0],e.opponent],"ids":[],"game":e.game})
	elif not d.first_run.is_empty():
		var e: Dictionary = d.first_run
		pages.append({"title":"第一分","caption":year_name(e.year)+"    /    "+e.title,
			"body":"对阵"+e.opponent+"。"+(("青汐" if e.get("side")==1 else e.opponent)+"的"+e.run+"跑过了本垒。" if e.run!="" and e.get("side") in [0,1] else "记分牌上第一次有了分数。"),"ids":[],"game":e.game})
	else:
		pages.append({"title":"第一次列队","caption":"四月    /    青汐高中","body":"记分牌还空着。我们在本垒前排成一行。","ids":[]})
	if not d.first_gift.is_empty():
		var g: Dictionary = d.first_gift
		pages.append({"title":"第一份传承","caption":year_name(g.year)+"    /    "+g.gift,
			"body":player(g.from).name+"把"+g.gift+"交给了"+player(g.to).name+"。","ids":[g.from,g.to]})
	elif d.first_pair.size()==2:
		pages.append({"title":"同一组的两个人","caption":"训练记录","body":player(d.first_pair[0]).name+"和"+player(d.first_pair[1]).name+"曾经一起加练。","ids":d.first_pair})
	else: pages.append({"title":"同一块红土","caption":"棒球部","body":"训练本上没有结对记录，留下的是这支队伍的名字。","ids":d.members})
	if d.archives.size():
		var last: Dictionary = d.archives.back()
		pages.append({"title":"最后一位毕业生","caption":"三月下旬    /    背号 %02d"%last.number,"body":last.name+"交回了队服。"+("最后一次出场，对阵"+last.last.opponent+"。" if last.last.size() else "没有正式出场记录。"),"ids":[last.id]})
	else: pages.append({"title":"全队合照","caption":"三月下旬","body":"大家在本垒前站好，向镜头挥了挥手。","ids":d.members})
	return pages
