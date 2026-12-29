## G4. Separate speakers and cosmetic random stream. No event feeds back
## into gameplay. The short calls are local, pre-rendered Chinese speech.
extends Node
var voice := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var cheer := AudioStreamPlayer.new()
var calls := {}
var peak := 0.0
var settings: Dictionary
var last := ""
var duck := 0.0
var paused := false

func _ready() -> void:
	for speaker in [voice,wind,cheer]:
		add_child(speaker)
	for word in ["ball","change","end","foul","home","out","safe","strike","walk"]:
		var path: String = "res://actors/calls/"+word+".wav"
		calls[word] = AudioStreamWAV.load_from_file(path) if FileAccess.file_exists(path) else load(path)
	wind.stream = _bed(false)
	cheer.stream = _bed(true)
	wind.volume_db = -65
	cheer.volume_db = -65
	wind.play()
	cheer.play()

func _bed(crowd: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	var r := RandomNumberGenerator.new()
	r.seed = 48551 if crowd else 311
	var rate := 16000
	var frames := rate*4
	var data := PackedByteArray()
	data.resize(frames*2)
	var low := 0.0
	var slow := 0.0
	for i in frames:
		var t := i/float(rate)
		low = lerpf(low,r.randf_range(-1,1),.53 if crowd else .047)
		slow = lerpf(slow,low,.13)
		var v := (low-slow)*(.67+.18*sin(9*t)+.15*cos(13*t)) if crowd else slow*(.68+.3*sin(3*t))
		if not crowd:
			v += .011*sin(14950*t+sin(t*28)*3)*pow(.5+.5*sin(19*t),3)
		var edge := clampf(minf(t,4-t)*9,0,1)
		data.encode_s16(i*2,roundi(clampf(v*edge,-1,1)*27000))
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = frames
	clip.data = data
	return clip

func say(word: String) -> void:
	if word not in calls or settings.voice==0:
		return
	voice.stop()
	voice.stream = calls[word]
	voice.volume_db = linear_to_db(settings.voice*.009)
	voice.play()
	last = word

func call_play(result: Dictionary) -> void:
	if result.get("status")!="committed":
		return
	var words := {"called_strike":"strike","swing_miss":"strike","ball":"ball","walk":"walk",
		"strikeout":"out","fair":"safe","catch":"out","home_run":"home","foul":"foul"}
	var word: String = words.get(result.call,"safe")
	if result.outs.size():
		word = "out"
	elif result.scorers.size() and word!="home":
		word = "safe"
	say(word)
	if result.call!="foul":
		peak = 2.2 if result.scorers.size()>0 else .65 if result.outs.size() else .15

func _process(delta: float) -> void:
	if settings.is_empty():
		return
	peak = maxf(0,peak-delta)
	duck = maxf(0,duck-delta)
	var base := float(settings.ambient)*.01
	var atten := .22 if paused else .35 if duck>0 else 1.0
	wind.volume_db = linear_to_db(maxf(.00001,base*.25*atten))
	cheer.volume_db = linear_to_db(maxf(.00001,base*(.041+.58*smoothstep(0,1.4,peak))*atten))
