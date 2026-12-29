## Procedural bench spectators. Each group is batched once, with no per-seat process.
extends Node3D
const K = preload("res://art/kit.gd")
var banks := []
var wave := 0.0
var excitement := 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1711
	_section(Vector3(0,0,12),PI,32,8,rng)
	for side in [-1,1]:
		_section(Vector3(24.8*side,0,-3.2),-side*2.43,24,6,rng)
		_section(Vector3(47.9*side,0,-28.2),-side*2.49,33,4,rng)

func _section(origin: Vector3, yaw: float, width: int, rows: int, rng: RandomNumberGenerator) -> void:
	var stand := K.node(self,"Bleachers",origin)
	stand.rotation.y = yaw
	var bank := []
	for i in 2:
		var group := K.node(stand,"Supporters")
		banks.append(group)
		bank.append(group)
	for row in range(1,rows):
		for seat in width:
			if seat%7==0 or rng.randf()<.32:
				continue
			var parent: Node3D = bank[(seat/5+row)%2]
			var p := Vector3(seat-width*.5+.6,2.58+row*.43,-row*.88-.72)
			var shirt: String = ["c2cdba","275366","157978","264354","bf744d","bca85d"][rng.randi_range(0,5)]
			var cap := "21485a" if rng.randf()<.6 else "26443d"
			var high := rng.randf_range(.44,.59)
			K.oval(parent,p+Vector3.UP*.24,Vector3(.235,high*.55,.173),shirt,8)
			K.oval(parent,p+Vector3.UP*high,Vector3(.148,.156,.146),"bf9072",8)
			K.oval(parent,p+Vector3.UP*(high+.07),Vector3(.16,.11,.163),cap,8)
			for arm in [-1,1]:
				K.rod(parent,p+Vector3(.17*arm,.35,0),p+Vector3(.21*arm,.22,.27),.055,shirt,1,5)
				K.rod(parent,p+Vector3(.12*arm,.03,.33),p+Vector3(.13*arm,-.32,.39),.084,cap,1,5)
	for node in bank:
		K.batch(node)

func _process(dt: float) -> void:
	wave += dt
	for i in banks.size():
		banks[i].position.y = (.014+.092*excitement)*sin(wave*(2.5+3*excitement)+i*2.4)
