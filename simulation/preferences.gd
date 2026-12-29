## H2. A profile contains display/input choices only, never an active match.
extends RefCounted
const DEFAULTS := {"first":true,"last":0,"strong":false,"features":false,"light":0,"replays":true,"display":0,"input":0,"easy":false,
	"horizontal":false,"auto":false,"focus":true,"contrast":true,"size":0,"opaque":true,
	"rhythm":true,"predict":true,"guide":true,"continuation":false,"master":80,
	"effects":90,"ambient":38,"voice":80,"music":60,"vibration":40,
	"dead":14,"sensitivity":100,"steady":true,"flash":false,"seen_force":false,"seen_tag":false,
	"school":1,"side":1,"keys":{},"buttons":{}}
const KEYBOARD := {"base1":KEY_D,"base2":KEY_W,"base3":KEY_A,"base4":KEY_S,"advance":KEY_E,
	"return":KEY_Q,"all":KEY_R,"bunt":KEY_SHIFT,"focus":KEY_SPACE,"book":KEY_TAB}
const PAD := {"base1":JOY_BUTTON_DPAD_RIGHT,"base2":JOY_BUTTON_DPAD_UP,"base3":JOY_BUTTON_DPAD_LEFT,
	"base4":JOY_BUTTON_DPAD_DOWN,"advance":JOY_BUTTON_RIGHT_SHOULDER,"return":JOY_BUTTON_LEFT_SHOULDER,
	"all":JOY_BUTTON_Y,"power":JOY_BUTTON_X,"book":JOY_BUTTON_BACK}
# Contextual defaults use X/Y only outside the original action's phase.
const EXTRA_KEY := {"steal":KEY_T,"jump":KEY_SPACE,"awake":KEY_F,"alternate":KEY_G,"traits":KEY_H,"watch":KEY_V}
const EXTRA_PAD := {"steal":JOY_BUTTON_Y,"jump":JOY_BUTTON_X,"awake":JOY_BUTTON_RIGHT_STICK,
	"alternate":JOY_BUTTON_LEFT_STICK,"traits":JOY_BUTTON_RIGHT_SHOULDER,"watch":JOY_BUTTON_X}
const VERSION := 1
var path := "user://quick-preferences.json"
var values := DEFAULTS.duplicate(true)
var read_only := false
var warning := ""
var serial := 0

func _init(file_name := "") -> void:
	if file_name!="":
		path = file_name

func _decode(file_name: String, set_serial := false) -> Dictionary:
	if not FileAccess.file_exists(file_name):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(file_name))
	if not parsed is Dictionary:
		return {}
	if int(parsed.get("version",0))>VERSION:
		read_only = true
		warning = "设置来自更新版本，已保留原文件"
		return {}
	if parsed.get("mode")!="settings" or int(parsed.get("version",0))!=VERSION:
		return {}
	var payload: String = str(parsed.get("payload",""))
	if payload.sha256_text()!=parsed.get("check"):
		return {}
	var data = JSON.parse_string(payload)
	if not data is Dictionary:
		return {}
	# Fields added in P5. Preserve existing display, tutorial and bindings.
	if not data.has("features") and data.get("last") in [2.0,3.0]: data.last += 2
	for key in ["strong","features","light","replays"]:
		if not data.has(key): data[key] = DEFAULTS[key]
	for key in DEFAULTS:
		if not data.has(key):
			return {}
		if typeof(DEFAULTS[key])==TYPE_INT and typeof(data[key]) in [TYPE_INT,TYPE_FLOAT]:
			data[key] = int(data[key])
		if typeof(DEFAULTS[key])!=typeof(data[key]):
			return {}
	for name in ["keys","buttons"]:
		for key in data[name]:
			if typeof(data[name][key]) not in [TYPE_INT,TYPE_FLOAT]:
				return {}
			data[name][key] = int(data[name][key])
	for key in ["school","side","input","display"]:
		if data[key] not in [0,1]:
			return {}
	for key in ["master","effects","ambient","voice","music","vibration"]:
		if data[key]<0 or data[key]>100:
			return {}
	if data.dead<0 or data.dead>50 or data.sensitivity<40 or data.sensitivity>200:
		return {}
	if data.size not in [0,1,2] or data.last not in range(7) or data.light not in range(4):
		return {}
	if set_serial:
		serial = int(parsed.get("last",0))
	return data

func load_values() -> Dictionary:
	var data := _decode(path,true)
	if data.is_empty() and not read_only:
		data = _decode(path+".bak",true)
		if not data.is_empty():
			warning = "主设置损坏，已恢复上一版"
		elif FileAccess.file_exists(path) and not read_only:
			warning = "无法读取设置，暂用默认值"
	if not data.is_empty():
		values = data
		_fit_extras(false)
		_fit_extras(true)
	return values

func save() -> bool:
	if read_only:
		return false
	var payload := JSON.stringify(values)
	var temp := path+".new"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(JSON.stringify({"version":VERSION,"content":"1.0","mode":"settings","last":serial+1,
		"saved":Time.get_datetime_string_from_system(true),
		"payload":payload,"check":payload.sha256_text()}))
	file.close()
	if _decode(temp).is_empty():
		return false
	var dir := DirAccess.open(path.get_base_dir())
	if not _decode(path).is_empty():
		if dir.copy(path,path+".bak")!=OK:
			return false
	if read_only:
		return false
	if dir.rename(temp,path)!=OK:
		return false
	serial += 1
	return true

func code(action: String, pad: bool) -> int:
	var base: Dictionary = PAD.merged(EXTRA_PAD) if pad else KEYBOARD.merged(EXTRA_KEY)
	return values.buttons.get(action,base.get(action,-1)) if pad else values.keys.get(action,base.get(action,-1))

# Before the pitch, during it, on a live ball and in review. A shared
# controller button is safe when neither context can dispatch both commands.
const CONTEXT := {"book":15,"power":2,"bunt":2,"focus":2,"steal":1,"awake":1,
	"alternate":1,"traits":1,"jump":4,"watch":8}

func _conflicts(a: String, b: String) -> bool:
	return (int(CONTEXT.get(a,4)) & int(CONTEXT.get(b,4)))!=0

func _fit_extras(pad: bool) -> void:
	var old: Dictionary = PAD if pad else KEYBOARD
	var extra: Dictionary = EXTRA_PAD if pad else EXTRA_KEY
	var overrides: Dictionary = values.buttons if pad else values.keys
	var candidates := [JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_LEFT_STICK,JOY_BUTTON_Y,JOY_BUTTON_X,
		JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_BACK] if pad else [
		KEY_I,KEY_J,KEY_K,KEY_L,KEY_O,KEY_P,KEY_U,KEY_Z,KEY_X,KEY_C,KEY_B,KEY_N,KEY_Y,KEY_TAB]
	for action in extra:
		if overrides.has(action): continue
		var blocked := []
		for other in old.merged(extra):
			if action!=other and _conflicts(action,other):
				blocked.append(code(other,pad))
		if extra[action] in blocked:
			for candidate in candidates:
				if candidate not in blocked:
					overrides[action] = candidate
					break

func bind(action: String, input: int, pad: bool) -> bool:
	var base: Dictionary = PAD.merged(EXTRA_PAD) if pad else KEYBOARD.merged(EXTRA_KEY)
	if not base.has(action):
		return false
	var reserved := [JOY_BUTTON_START,JOY_BUTTON_A,JOY_BUTTON_B] if pad else [KEY_ESCAPE,KEY_ENTER,
		KEY_KP_ENTER,KEY_1,KEY_2,KEY_3,KEY_4,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_F2,KEY_F3,KEY_F4,KEY_M]
	if input in reserved:
		return false
	var extra: Dictionary = EXTRA_PAD if pad else EXTRA_KEY
	var controls: Dictionary = values.buttons if pad else values.keys
	for key in base:
		if key==action or code(key,pad)!=input: continue
		if key in extra and action not in extra and not controls.has(key): continue
		if (key not in extra and action not in extra) or _conflicts(key,action): return false
	controls[action] = input
	_fit_extras(pad)
	return true
