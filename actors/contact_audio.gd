## Short unpitched impacts and air movement. Independent of the simulation RNG.
extends Node
const Drill = preload("res://simulation/practice.gd")
const Swing = preload("res://simulation/swing.gd")
const RATE := 24000
# Duration, resonant body, attack noise, body gain, decay, air gain.
const TYPES := {
	"release":[.115,0,0,0,1,.12],
	"swish":[.145,0,0,0,1,.26],
	"mitt":[.185,172,.72,.51,36,0],
	"barrel":[.265,670,.68,.71,26,0],
	"wood":[.205,480,.50,.62,33,0],
	"edge":[.14,1210,.62,.33,53,0],
	"bunt":[.115,385,.25,.31,44,0],
	"bounce":[.12,126,.19,.31,46,0],
}
var sounds := {}
var played := {}
var sequence := -1
var muted := false
var channels: Array[AudioStreamPlayer] = []
var next := 0
signal cue(kind: String, sample: AudioStreamWAV)

func _ready() -> void:
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -3
		add_child(voice)
		channels.append(voice)
	for kind in TYPES:
		sounds[kind] = []
		for i in 3:
			sounds[kind].append(_make(kind,i))

func _make(kind: String, version: int) -> AudioStreamWAV:
	var a: Array = TYPES[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 17+version*81+kind.hash()
	var n := roundi(a[0]*RATE)
	var bytes := PackedByteArray()
	bytes.resize(n*2)
	var air := 0.0
	var bass := 0.0
	var hz: float = a[1]*(.945+.055*version)
	for i in n:
		var t := i/float(RATE)
		var noise := rng.randf_range(-1,1)
		air += .32*(noise-air)
		bass += .1*(noise-bass)
		var y := 0.0
		if a[5]>0:
			y = (air-bass)*a[5]*pow(sin(PI*t/a[0]),2)
		else:
			var phase := TAU*hz*t
			var body := sin(phase)+.55*sin(2.41*phase)+.28*sin(4.17*phase)
			y = body*a[3]*exp(-a[4]*t)*.51 + noise*a[2]*exp(-120*t)
			if kind=="barrel":
				y += .37*sin(580*t)*exp(-22*t)
			if kind=="mitt" or kind=="bounce":
				y += bass*1.5*exp(-45*t)
			y *= minf(t*3300,1)
		bytes.encode_s16(i*2,roundi(29000*tanh(y)))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	sample.data = bytes
	return sample

func _play(kind: String) -> void:
	if played.has(kind):
		return
	played[kind] = true
	if muted:
		return
	var voice := channels[next]
	next = (next+1)%channels.size()
	var sound: AudioStreamWAV = sounds[kind][sequence%3]
	voice.stream = sound
	voice.play()
	cue.emit(kind,sound)

func sync(d: Drill) -> void:
	if d.state!=Drill.PLAY or d.paused:
		return
	if sequence != d.sequence:
		sequence = d.sequence
		played.clear()
	if d.t>=0:
		_play("release")
	var s := d.swing
	if s.mode in [Swing.NORMAL,Swing.POWER]:
		_play("swish")
	if d.path:
		_play("bunt" if s.mode==Swing.BUNT else "barrel" if s.barrel() else "wood" if s.quality>.40 else "edge")
		if d.t>=d.pitch.contact_time+d.path.flight_time:
			_play("bounce")
	elif d.t>=d.pitch.glove_time:
		_play("mitt")
