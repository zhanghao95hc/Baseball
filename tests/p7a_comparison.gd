## H5. Paired exploratory run using the same pitch driver as p4_series.
## Only the experimental batter sees a 12 mm higher power-swing cursor.
## Nothing here is referenced by the game.
extends SceneTree
const Quick = preload("res://simulation/quick_game.gd")
const DT := 1./120.
const COLUMNS := "seed,raised_mm,qingxi_side,pitch,side,inning,outs_before,bases_before,batter,mode,contact,angle,call,hit,outs,batter_out,scored,bases_after,pa"
class Raised extends Quick:
	func _observe() -> void:
		super()
		if not reading_ball.is_empty() and reading_ball.swings and mode==Swing.POWER:
			planned_bat.y += .012

var failed := []
var csv: FileAccess

func _play(i: int, variant: bool) -> void:
	var d: Quick = Raised.new(Quick.STANCE,1.2) if variant else Quick.new(Quick.STANCE,1.2)
	var source := 240031+i*53
	d.setup(1,i%2,{"auto":true},source)
	var s := d.match_state
	while not s.finished and s.version<260:
		var turn := s.version
		if turn: d.ready_pitch()
		d.batting = true
		d.start()
		d.batting = false
		d.prior = d.brain.anticipate()
		d.t = .2
		for frame in 3600:
			d.advance(DT)
			if d.settled>=0: break
		var r := d.ruling
		if d.settled<0 or r.get("status")!="committed" or s.validation_error()!="" or s.version!=turn+1:
			failed.append([source,variant,turn,r.get("status"),s.validation_error()])
			return
		var retired := false
		for out in r.outs:
			if out.id==r.before.batter: retired = true
		var w := d.swing
		csv.store_csv_line(PackedStringArray([source,12 if variant else 0,i%2,s.version,r.before.side,r.before.inning,
			r.before.outs,_mask(r.before.bases),r.before.batter,w.mode,int(w.hit),w.elevation if w.hit else "",
			r.call,int(r.hit),r.outs.size(),int(retired),r.scorers.size(),_mask(r.bases),int(r.completed)]))
	if not s.finished or s.inning!=3 or s.version!=s.pitch_count[0]+s.pitch_count[1]:
		failed.append([source,variant,"termination"])

func _mask(bases: Array) -> int:
	return int(bases[0]!=0)+2*int(bases[1]!=0)+4*int(bases[2]!=0)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := "res://.p7a-captures/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	csv = FileAccess.open(dir+"pairs-"+args[0]+".csv",FileAccess.WRITE)
	csv.store_line(COLUMNS)
	for i in range(int(args[0]),int(args[2]),int(args[1])):
		_play(i,false)
		_play(i,true)
		csv.flush()
	csv.close()
	print("P7A_PAIRS ",args[0]," ",failed)
	quit(0 if failed.is_empty() else 1)
