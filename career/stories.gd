## E3 / F4. The team inbox and the six player pages point to the same events.
## A reply belongs to this career, independently of the global read marker.
extends "res://career/chronicle.gd"
const CAST := [19,14,13,11,24,6]
const NAMES := {19:"林川",14:"夏野",13:"白石",11:"风间",24:"宫泽",6:"黑崎"}
const GIFTS := {19:"last",14:"hero",11:"guard",24:"summer",6:"ace"}
const TITLES := {19:"投手板上的鞋印",14:"练习后的十分钟",13:"橡皮擦过的封面",11:"给田径队的信",24:"请再念一遍",6:"第几球交给你"}
const LEADS := {
	19:"他想投完九局。上场前，总把右手藏在背后。",
	14:"收完球，他还会在本垒前摆上一排空罐。",
	13:"想当捕手教练的白石，有一本谁也认不全的暗号。",
	11:"隔壁跑道的同学还没见过他在中外野接球。",
	24:"他替别人扶了两年球棒，背熟了广播室的开场词。",
	6:"白岬的左投手想自己决定，哪一球之后交出手套。"}
# [first reply, answer, alternative reply, answer]. None changes a score.
const TALK := {
	19:["拿手套给他","林川把手伸了出来。「接一下。你别说我手心全是汗。」","一起翻记分簿","「把垒上那几个人也画上吧。空着练，我就不紧张了。」"],
	14:["摆好空罐","「再往三垒那边挪一寸。碰倒它，跑者就到二垒了。」","替他守门","夏野把球棒握短了一截。「教练来了就咳一声，拜托。」"],
	13:["让他教一次","「先看我的手腕。暗号会变，这个动作不会。」","留着铅笔印","「那我只擦名字。下一个人得知道我也改错过。」"],
	11:["把信寄出去","「邮票我有。你来写地址，我的字跑得太快。」","约在外野见","「好。别坐本垒后面，站中外野那棵树下才看得见。」"],
	24:["念他的名字","「青汐高中，宫泽。」他扶正头盔。「能再念一遍吗？」","陪他留场","「等一下，灯先别关。我还有一棒想留给自己。」"],
	6:["问他还剩几球","「数过了。真要交球的时候，我会自己招手。」","把球还给他","黑崎把球塞回口袋。「下回带两颗来，省得你跑。」"]}

const FOLLOW_UP := {
	"loaded":["把球交给他","「手套往外挪一点。对，就那儿。」","先叫他喘口气","林川数到三，慢慢把攥紧的手松开了。"],
	"relieved":["借他一支笔","「谢谢。这次用铅笔，明天想通了还能改。」","一起重看","「从有人上垒那一球开始吧。我好像从那儿就急了。」"],
	"advance":["当然算","「那，明天再借我几只空罐。」","问问跑者","「他刚才说跑得正舒服。你听见了吧？」"],
	"signals":["指给我看","「把这页举到光底下，两道圈就对上了。」","替他削铅笔","「别削得太尖。上次写到第八局，把纸都划破了。」"],
	"cover":["留着旧封面","「擦不干净的那一笔，就让它留着吧。」","请他落款","「写在最后一页吧。前面还要给他们记东西。」"],
	"miss":["帮他拍掉草屑","「后背还有吗？别让我顶着一块草皮回教室。」","再来一球","「这回把球往左打。我刚才就差那一步。」"],
	"letter":["一起去看接力","「我坐最后一弯。那边能看清他们怎么交棒。」","替他贴上邮票","信封里多了一张画着中外野路线的小纸条。"],
	"pinch":["学广播念一遍","「对，就是这个调子。后面还有我的背号。」","接过他的球棒","「原来打完这一棒，也有人替我拿啊。」"],
	"bench":["按下录影键","「手别抖。我要把脚步也拍进去，给明年的学弟看。」","再等他一会儿","最后一盏灯灭了。宫泽把球棒擦干净，放回架子。"]}

static func dialogue(entry: Dictionary) -> Array:
	var tag: String = entry.branch
	if tag.begins_with("crown"):
		return ["一起拍张照","「再挤一挤。把站在最旁边的也照进去。」","把旗带回去","「明早校门口见。我们一起举着进校门。」"]
	if tag.begins_with("out"):
		return ["等他一起走","「好。走慢点吧，末班车还早。」","收好记分簿","「别把这一页撕了。比分也留着。」"]
	return FOLLOW_UP.get(tag,TALK[entry.actor])

func chapters(uid: int) -> Array:
	var rows := []
	for e in d.events:
		if e.get("actor")==uid: rows.append(e)
	return rows

func last_duel() -> Dictionary:
	var last := {}
	for book in d.history+[d]:
		for log in book.games:
			if log.get("facts",{}).has("ace"): last = log.facts.ace
	return last

func answered(uid: int) -> bool:
	for e in d.events:
		if e.get("actor")==uid and e.reply>=0: return true
	return false

func unlocked() -> Array:
	var list := []
	for uid in GIFTS:
		if answered(uid) and (uid in d.members or (uid==6 and d.year<=2)): list.append(GIFTS[uid])
	return list

func can_answer(e: Dictionary) -> bool:
	if e.is_empty() or e.reply>=0 or day()>e.until or d.phase=="closed": return false
	return d.year<=2 if e.actor==6 else e.actor in d.members or e.actor in d.seniors

func answer(uid: int, key: String, option: int) -> bool:
	if option not in [0,1]: return false
	for e in chapters(uid):
		if e.id!=key or not can_answer(e): continue
		e.reply = option
		d.read_index[key] = true
		d.serial += 1
		return true
	return false

func _scene(uid: int, tag: String, title: String, quote: String, evidence: String, game := "", deadline := 0) -> void:
	var code := "story/%d/"%uid+tag
	for e in d.events:
		if e.code==code: return
	var until := deadline if deadline else mini(24,d.turn+4)
	post(code,3,[uid] if uid!=6 else [],NAMES[uid]+"  ·  "+title,quote,evidence,until,game)
	for e in d.events:
		if e.code==code:
			e.merge({"actor":uid,"reply":-1,"branch":tag})
			break

func _intro(log: Dictionary) -> void:
	for uid in [19,14,13,11,24]:
		if uid not in d.members or not chapters(uid).is_empty(): continue
		var played: bool = uid in log.appearances
		var proof := "本场未出场，留在休息区。"
		if played: proof = "%s出场，记分簿上有他的名字。"%("代打" if log.appearances[uid]=="PH" else role_name(log.appearances[uid]))
		var line := ""
		match uid:
			19: line = "「刚才握球那只手，你看见没有？」" if log.appearances.get(19)=="P" else "「我在牛棚等了半天。真叫到我，会不会手抖啊？」"
			14: line = "「等人走了，帮我把这几个罐子摆成一排。小声点。」"
			13: line = "「假如我当教练，你看得懂这页吗？我刚才自己都认错了。」"
			11: line = "「田径队问我，外野站得那么远，接得到球吗？」"
			24: line = "「刚才广播里念的真是我吧？我光顾着看投手了。」" if log.get("facts",{}).get("ph",0) else "「广播室的窗户开着。连他们翻名单的声音都听得见。」"
		_scene(uid,"first",TITLES[uid],line,proof,log.id,mini(24,d.turn+6))

func observe_game(log: Dictionary) -> void:
	if not log.has("facts"): return # Older scorebooks carry no reconstructed actions.
	var f: Dictionary = log.facts
	_intro(log)
	if 19 in d.members and log.appearances.get(19)=="P":
		if f.loaded:
			_scene(19,"loaded","伸出来的手","「别叫人来。下一颗还给我投。」他说着，先把掌心在裤子上蹭干了。","第 %d 球，林川在投手板上面对满垒。"%f.loaded,log.id)
		if f.relieved:
			_scene(19,"relieved","换投以后","「这页能借我一晚吗？下回再遇到他们，第一球我想换个地方。」","林川被换下，散场后带走了记分簿。",log.id)
	if 13 in d.members and 13 in log.appearances:
		var marks := pencil_marks()
		if marks.size()==2:
			_scene(13,"signals","两道铅笔圈","「第二次我没喊。你看，他自己就把球棒收回去了。」" if marks[1].get("take",false) else "「这两颗都是请你出手的。先把落点圈起来，再猜他想做什么。」","暗号本记下两次引诱球。九月起可在学长传承中选接棒人。",log.id,24)
	if 11 in d.members and 11 in log.appearances:
		if f.miss: _scene(11,"miss","草屑","「摔那一下倒不疼。别把照片寄过去，等我再试一次。」","第 %d 球，风间飞扑落空。"%f.miss,log.id)
		if f.stop:
			var missed := chapters(11).filter(func(e): return e.branch=="miss")
			if missed.size() and (missed[0].game!=log.id or f.miss<f.stop):
				_scene(11,"letter","从跑道传来的信","「上回你扑了个空，这回球真停在你手里了。下次换你来看我们接棒！」","飞扑落空之后，风间在第 %d 球把来球拦住。"%f.stop,log.id)
	if 24 in d.members and f.ph and 24 in log.appearances:
		var hit: bool = log.people.get(24,{}).get("H",0)>0
		_scene(24,"pinch","广播终于念到他","「递球棒的人换了。怎么轮到我接，我连哪一头朝前都忘了。」","第 %d 球以代打登场。"%f.ph+("本场留下安打。" if hit else "散场后，他又留在笼里挥了一轮。"),log.id)
	if f.has("ace"):
		var ace: Dictionary = f.ace
		var duel := "duel%d"%d.year+"_"+str(d.turn)
		var words := "「今天留了几分力。下次交球，我想自己走到教练跟前。」"
		if ace.conserve: words = "「上次手都抬不起来。这回我提前收了力，你听得出球进手套的声音吗？」"
		elif ace.spent: words = "「手套突然重得要命。下回，在那之前我就自己喊停。」"
		_scene(6,duel,"交球之前",words,"投了 %d 球。"%ace.pitches+("本场体力耗尽。" if ace.spent else "收场时尚有余力。"),log.id)
	if d.defeat==d.turn or d.national==4: _last_summer(log)

func _last_summer(log: Dictionary) -> void:
	var won: bool = d.national==4
	for uid in [19,14,13,11,24]:
		if uid not in d.members: continue
		var tag := "crown" if won else "out"
		var played: bool = uid in log.appearances
		var notice: String = "全国冠军" if won else log.title+"止步"
		var words := ""
		if not played:
			words = "「我没上场。能让我把冠军旗带回教室吗？」" if won else "「没听见我的名字，比赛就结束了。我去把休息区扫完。」"
		else:
			match uid:
				19: words = "「九局的记分纸，我想贴在床头。」" if won else "「明天要是还下雨，就去走廊里练握球吧。」"
				14: words = "「奖杯先借我十分钟。想拿给陪我练短打的人看。」" if won else "「我先把空罐收好。明天，还来吗？」"
				13: words = "「冠军合照里，记得把写记分簿的人叫过来。」" if won else "「这一页写到这儿。后面的空白，留给你们。」"
				11: words = "「把旗给我！这回绕场一圈，我保证慢点跑。」" if won else "「他们已经在拆边线了。我再往中外野跑一趟。」"
				24: words = "「把广播的录音留给我吧，最后那句青汐高中。」" if won else "「扫完场再走。球棒放那儿，我来擦。」"
		_scene(uid,tag+str(d.year),notice,words,notice+"。"+("本场出场。" if played else "本场未出场。"),log.id,19)
	if d.year==1 and 24 in d.members and not chapters(24).any(func(e): return e.branch=="pinch"):
		_scene(24,"bench","关灯以前","「今天也没轮到我代打。你按一下录影键，等我挥完再关灯。」","夏天没有代打记录。"+("练习录像单独保存在人物册。" if not film().is_empty() else ""),log.id,24)

func pencil_marks() -> Array:
	var marks := []
	for book in d.history+[d]:
		for log in book.games:
			if 13 not in log.appearances: continue
			for dot in log.get("facts",{}).get("baits",[]):
				var copy: Dictionary = dot.duplicate()
				copy.opponent = log.opponent
				copy.game = log.id
				marks.append(copy)
				if marks.size()==2: return marks
	return marks

func film() -> Dictionary:
	for book in d.history+[d]:
		for log in book.games:
			if not log.get("film",{}).is_empty(): return log.film
	return {}

func after_drills() -> void:
	if 14 not in d.members or chapters(14).any(func(e): return e.branch=="advance"): return
	if not d.training.any(func(group): return group.type<9 and 14 in group.ids): return
	for book in d.history+[d]:
		for log in book.games:
			var f: Dictionary = log.get("facts",{})
			if not f.get("advance",0) or 14 not in log.appearances: continue
			var proof := "对%s第 %d 球，落后时用普通棒推进%s。"%[log.opponent,f.advance,player(f.runner).name]
			_scene(14,"advance","四棒的短打练习","夏野把最后一只空罐踢倒。「这样也算四棒吧？」",proof,log.id)
			return

func leave_notebook() -> void:
	if 13 not in d.seniors: return
	var hand: Dictionary = d.partners.get(13,{})
	var passed: bool = hand.get("type",-1)==3
	var caption := "暗号本收进陈列柜。" if hand.is_empty() else "白石选择把另一份训练心得交给后辈。"
	if passed: caption = "白石 → "+player(hand.to).name+"    原来的铅笔圈一直留在纸上。"
	_scene(13,"cover","封面上的名字","白石擦了半天，只擦掉了自己的名字。",caption,"",24)
