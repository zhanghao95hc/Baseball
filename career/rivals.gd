## E1-E3. Campaign identities outlive a uniform number. A fixture receives
## its own copies, with the local ids expected by MatchState and the replay.
extends RefCounted
const State = preload("res://rules/match_state.gd")
const Roster = preload("res://simulation/roster.gd")
const SCHOOLS := ["白岬","北川","松浦","潮见","城东","赤坂","绿丘","星陵","柏原","清泉","苍山","西岭","澄海","银杏","港南","东云","宁岛","杉森","阳台","松崎","深川","千鹤"]
# Lineup in hitting order, player profiles, pitching hand, V, control, spin,
# endurance, pitches, nine April starters and the two incoming cohorts.
const CLUBS := [
	["白岬工业","中轴长打，别让前三棒连续上垒","123456789","ACDEJPHBG",true,151,55,78,34,[0,3,4],"速水 结城 朝仓 桐谷 六原 黑崎 守屋 小森 千叶 藤谷 新田 晴海 中井 芦原 水野"],
	["北川商高","一二棒抢垒，捕手擅长封杀","218435796","ABCFDHEGP",false,134,64,58,57,[0,5,2],"原田 秋山 新井 宗田 高松 榊 岸本 三田 白川 水本 西田 小松 柳田 市原 波多野"],
	["松浦水产","外野回传快，二垒前要早做决定","129453786","GBDEDJHFP",true,139,60,71,48,[0,1,4],"清田 井川 冈岛 池上 今井 里见 若林 大森 佐伯 福原 三宅 早川 长冈 神田 菊池"],
	["潮见高中","多左打，低球常被拉向右外野","281539476","ABCEJGDHP",false,136,78,57,60,[0,5,1],"大庭 北原 工藤 长濑 津田 潮田 池田 渡海 东山 田代 西岛 若松 安西 村井 椎名"],
	["城东学园","长打集中在三到五棒，边角控球稳","128435976","BICEDFGHP",false,142,82,54,66,[0,2,3],"早濑 鸟居 井上 左近 浅井 内田 武田 矢吹 冈崎 桥本 青柳 仁科 大仓 赤井 日野"],
	["赤坂高专","强投搭配强肩捕手，注意高直球","182453796","GCBEFDHJP",true,147,56,69,55,[0,3,1],"赤松 松田 水泽 高梨 泷本 仓田 森山 花井 大井 二宫 立花 青山 寺原 久保田 矢部"],
	["绿丘高中","中线守备扎实，找两侧边线","218534976","BIACEDGHP",false,133,72,76,62,[0,6,2],"荒井 森下 上杉 桥田 立石 中泽 谷川 望月 矢野 藤沢 岩田 上田 五十岚 青岛 松永"],
	["星陵学园","前六棒连续施压，投手球速高","218453976","ACDEECGHP",false,150,72,75,74,[0,5,4],"千原 南田 北条 加纳 西冈 藤堂 赤羽 松山 及川 佐竹 出口 中谷 小坂 江口 关谷"],
	["柏原高中","擅长选球，三坏后小心狙击直球","812435796","IBCEDCGHP",true,141,79,65,73,[0,1,2],"中原 野仓 椿 高桥 井口 永井 户田 坂本 宫坂 日向 海老原 河本 安藤 小野寺 花村"],
	["清泉学院","一二棒上垒能力好，长打集中在左打","281459376","ABICEDJHP",false,138,84,74,62,[0,5,3],"泉谷 田岛 佐野 春日 早坂 吉川 和田 长谷川 辻 伊东 田口 菅野 新海 大山 锦户"],
	["苍山工大附高","右打火力强，投手擅长压低指叉","182354796","GCIDEEHJP",false,148,68,81,57,[0,4,1],"武井 堀川 诚田 江藤 松下 丸山 三桥 北村 鹿岛 佐田 麻生 庄司 尾崎 北野 安田"],
	["西岭高中","投手耐力好，首轮打席就要抢机会","128457396","BIADCHFGP",true,143,77,67,87,[0,3,2],"峰岸 内海 铃木 鹤见 马场 岩井 西村 山冈 原口 真田 德永 佐仓 小西 片山 石川"],
	["澄海海事","外野脚程快，靠中段连接得分","219453786","AGCEDCHBP",true,145,61,86,69,[0,1,5],"海野 高岛 有马 井本 增田 大泽 伊藤 川原 小泉 江原 三原 岸田 大竹 星川 大宫"],
	["银杏学园","内野少有空隙，捕手也是中心打者","182745396","IBCHDEFJP",false,140,83,73,72,[0,6,3],"银山 小山 田中 榎本 宫原 早见 山下 千田 鸣海 中山 木原 林田 佐藤 有川 长谷"],
	["港南商高","前段速度突出，别放跑者去三垒","218543796","AAGDCEHBP",false,144,71,72,64,[0,5,1],"仓桥 南野 木下 片桐 谷口 河合 长尾 神崎 松本 吉野 小林 野崎 近藤 大石 室井"],
	["东云学园","曲球落差大，末段仍有长打","819425376","IBCDEEFHP",true,146,66,85,58,[0,3,4],"东条 晓山 千野 白井 河野 速见 黑田 大野 花田 松冈 御影 福田 三浦 泽口 水岛"],
	["宁岛高中","飞球守备范围大，注意二缝线内切","128435976","BAGEDFGHP",false,139,81,70,76,[0,5,2],"岛田 井田 洋平 长岛 杉山 柳泽 宫川 东海 关口 川田 岩城 海藤 岡田 小川 矢岛"],
	["杉森实业","下位打线也会拉长打席，留足体力","218453976","BICEDIFHP",true,142,75,79,77,[0,1,4],"杉田 本间 桥口 成田 山崎 柴田 北川 竹田 佐原 深泽 桐岛 久野 田边 前田 林原"],
	["阳台高中","高球速快节奏，避免第一球追打","182435796","ACBDEJHGP",false,149,63,77,65,[0,1,2],"日高 晴山 今村 楠木 北岛 久保 板仓 新谷 柳原 松岛 谷本 中尾 岩崎 安达 中岛"],
	["松崎学园","左投爱用慢球，等它进到手边","281453976","BICEDCGHP",true,137,80,89,67,[0,6,2],"松原 吉田 铃原 濑户 牧野 南条 江崎 高田 小池 山本 岸野 宗像 福山 平野 白鸟"],
	["深川工业","强肩封锁三垒线，四五棒都有长打","128354976","GCBDEEGHP",false,146,74,70,71,[0,4,5],"广田 冈田 平井 堂本 成濑 矶部 村上 水口 桥场 伊达 青田 牧田 吉冈 长田 藤井"],
	["千鹤学院","跑者耐心等机会，游击和二垒配合快","812453796","IACEDBHGP",true,144,83,77,78,[0,3,1],"鹤田 羽田 井原 千坂 柳井 神谷 日吉 早田 小宫 前川 鹤野 坂井 酒井 岩谷 北山"]
]
# Contact, power, discipline, running and batting side. Glove & arm follow E2.
const BATS := {
	"A":[64,38,64,88,true],"B":[68,44,70,74,false],"C":[72,62,69,58,true],
	"D":[62,83,52,53,false],"E":[55,87,56,44,true],"F":[58,61,48,56,false],
	"G":[64,48,57,78,false],"H":[54,63,66,46,false],"I":[63,53,80,62,true],
	"J":[56,69,44,55,true],"P":[43,39,53,51,false]
}
const SUB := {"C":["1B"],"P":[],"2B":["SS"],"SS":["2B"],"1B":["LF"],"3B":["1B"],"RF":["LF"],"LF":["RF"],"CF":["RF","LF"]}

static func report(index: int, year: int) -> Dictionary:
	var spec: Array = CLUBS[index]
	var names: PackedStringArray = spec[10].split(" ")
	var rows := []
	var order := []
	var staff: Dictionary
	for slot in 9:
		var uid := int(spec[2][slot])
		var role: String = State.DEFAULT_DEFENSE[0][uid-1]
		var initial := 1+((uid+1+index)%3)
		var grade := initial+year-1
		var local := uid-1 if grade<=3 else 9+int(initial==2)*3+floori((uid-1)/3.)
		var name: String = names[local]
		var batter: Array = BATS[spec[3][slot]]
		var glove: Array = Roster.GLOVES.get(role,[55,58])
		var white := index==0 and local<9
		var delta := 0 if white else posmod(index*7+local*13,9)-4
		var left: bool = bool(Roster.BATS[uid-1][4]) if white else batter[4]
		var throwing: bool = spec[4] if role=="P" else left and role in ["1B","RF","LF","CF"]
		if white: batter = Roster.BATS[uid-1]
		var p := {"id":uid,"number":uid,"school":0,"key":"%02d-%02d"%[index,local],"name":name,
			"grade":1+(grade-1)%3,"position":role,"main":role,"sub":SUB[role].duplicate(),"left":left,"throw_left":throwing,
			"contact":batter[0]+delta,"power":batter[1]-delta,"eye":batter[2]+delta,"speed":batter[3]-delta,
			"field":glove[0]+delta,"arm":glove[1]-delta,"control":30,"spin":30,"endurance":50,"pitches":[],"vmax":0}
		if role=="P":
			p.merge({"vmax":spec[5],"control":spec[6],"spin":spec[7],"endurance":spec[8],"pitches":spec[9].duplicate()},true)
			if local>=9:
				p.vmax -= 4
				p.control += 3
				p.spin -= 3
				p.endurance += 6
				p.pitches = [0,1,2] if index==0 else [0,2,5]
			staff = p
		order.append(uid)
		rows.append(p)
	return {"rival":index,"name":SCHOOLS[index],"school":spec[0],"note":spec[1],"order":order,"rows":rows,
		"pitcher":staff.name,"key":staff.key,"left":staff.throw_left,"vmax":staff.vmax,"pitches":staff.pitches,"year":year}

static func problem() -> String:
	if SCHOOLS.size()!=22 or CLUBS.size()!=SCHOOLS.size(): return "参赛学校数量"
	for index in CLUBS.size():
		var spec: Array = CLUBS[index]
		var who: String = SCHOOLS[index]
		if spec.size()!=11 or spec[2].length()!=9 or spec[3].length()!=9 or spec[10].split(" ").size()!=15: return who+" 资料长度"
		for i in 9:
			if spec[2].count(str(i+1))!=1 or not BATS.has(spec[3][i]): return who+" 第 %d 棒"%(i+1)
		for n in range(1,4):
			var side := report(index,n)
			var names := []
			for p in side.rows:
				if p.name=="" or p.name in names or not p.left is bool or not p.throw_left is bool: return who+" 姓名或投打侧"
				names.append(p.name)
				for stat in ["contact","power","eye","speed","field","arm","control","spin","endurance"]:
					if p[stat] not in range(1,100): return who+" "+p.name+" "+stat
				if p.position=="P":
					if p.pitches.size()!=3 or p.vmax not in range(110,161): return who+" 投手档案"
					for kind in p.pitches:
						if kind not in range(7) or p.pitches.count(kind)!=1: return who+" 球种"
	return ""
