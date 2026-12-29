## P1 poses on the same P0 skeleton. All ages are relative to the ball leaving the hand.
extends "res://actors/lineup.gd"
const Drill = preload("res://simulation/practice.gd")
const Swing = preload("res://simulation/swing.gd")
var session: Drill
var barrel_point := Vector3.ZERO
var contact_separation := 0.0

func present(drill: Drill, age: float) -> void:
	session = drill
	flight = drill.pitch
	mitt_point = flight.position_at(flight.glove_time)
	mitt_point.y = maxf(.12,mitt_point.y)
	pose_at(RELEASE+age)
	if drill.path:
		var after := maxf(0,age-flight.contact_time)
		ball.position = drill.path.position_at(after)
		ball.rotation.x = after*TAU*drill.swing.rpm/60.0
	else:
		ball.position.y = maxf(ball.position.y,F.RADIUS)

func _batting(t: float) -> void:
	super(t)
	if not session or session.swing.mode == Swing.TAKE:
		return
	var cmd := session.swing
	var age := t-RELEASE
	var bunt := cmd.mode == Swing.BUNT
	var strong := cmd.mode == Swing.POWER
	var impact: float = flight.contact_time if cmd.hit or bunt else cmd.pressed+Swing.LEAD[cmd.mode]
	var after := age-impact
	var load_time := .09 if bunt else maxf(.035,impact-cmd.pressed)
	var load := clampf((age-cmd.pressed)/load_time,0,1)
	var turn := smoothstep(0,1,load)
	var wrap := smoothstep(.0,.27 if strong else .24,after) if not bunt else 0.0
	var recover := smoothstep(.35,.76,after)
	var weight := 1.0-recover
	var goal := session.aim if bunt and not session.resolved else cmd.aim
	if cmd.hit and (not bunt or session.resolved):
		goal = session.pitch.contact
	if hitter.get_parent()!=self and hitter.get_parent().scale.x<0:
		goal.x = -goal.x
	goal.y = clampf(goal.y,.20,1.53)
	# The middle of the barrel is just behind the ball. The two hand sockets belong
	# to the handle, even when we adjust the bat plane for an outside or low pitch.
	var reach := clampf(.635+.22*goal.x,.51,.704)
	var tilt := clampf((goal.y-1.19)*.61,-.74,.19)
	var plane := clampf(cmd.delta_ms*.003,-.18,.18) if not bunt else goal.x*.26
	var contact_dir := Vector3(1,tilt,plane).normalized()
	var axis := goal + Vector3(0,-.018,.058)
	var grip := axis - contact_dir*reach
	var shaft := contact_dir
	var rest_grip := bat.position
	var rest_axis := bat.basis.y
	if bunt:
		grip = rest_grip.lerp(grip,turn)
		shaft = rest_axis.slerp(contact_dir,turn)
	elif after < 0:
		# Knob leads the barrel. Uncoil the wrists over the last part of the stride.
		var drive := pow(load,1.65)
		grip = rest_grip.lerp(grip,turn) + Vector3(.13,0,.045)*sin(PI*turn)
		var swept := Vector3(sin(drive*PI*.5),lerpf(.46,tilt,drive),cos(drive*PI*.5)).normalized()
		shaft = rest_axis.slerp(swept,smoothstep(0,.57,load)).slerp(contact_dir,smoothstep(.84,1,load))
	else:
		var progress := clampf(after/(.27 if strong else .24),0,1)
		var follow := Vector3(-1.12,1.54 if strong else 1.45,-.43)
		grip = grip.lerp(follow,wrap)+Vector3(-.025,.06,-.33)*sin(PI*progress)
		var arc := 3.74*(1.0-pow(1.0-progress,2))
		shaft = Vector3(cos(arc),lerpf(tilt,.78,wrap),-sin(arc)).normalized()
		shaft = contact_dir.slerp(shaft,smoothstep(0,.15,progress))
	grip = rest_grip.lerp(grip,weight)
	shaft = rest_axis.slerp(shaft,weight).normalized()
	var rotate := turn*weight
	var drop := clampf((.85-goal.y)*.26,0,.16)
	var shift := clampf(goal.x*.38,-.09,.17)
	hitter.pose(Vector3(-.936+(.088+shift)*rotate,.895-drop*rotate,-.18-.166*rotate),
		1.19+(.84 if bunt else 1.13)*rotate+.8*wrap*weight,.14+(.13+drop*.6)*rotate,
		2.69-.63*turn+.94*smoothstep(.01,.35,after),.055+.22*rotate*(1-wrap),-.09-.16*rotate*(1-wrap))
	hitter.leg(0,Vector3(-.963,.024*rotate,.113),1.43+.84*rotate,Vector3(-.55,.56,.22-.42*rotate))
	hitter.leg(1,Vector3(-.927,0,-.622-.064*rotate),1.99+.26*rotate,Vector3(-.55,.56,-.747))
	bat.transform = Transform3D(K.basis_y(shaft),grip)
	barrel_point = grip+shaft*reach
	contact_separation = barrel_point.distance_to(session.pitch.contact)
	var right_hand := .065 + (.30*rotate if bunt else 0.0)
	grip_points = PackedVector3Array([grip+right_hand*shaft,grip-.044*shaft])
	hitter.arm(0,grip_points[0],Vector3(-.9,1.235,.62).lerp(Vector3(-.74,.57,-.11),rotate))
	hitter.arm(1,grip_points[1],Vector3(-.48,1.01,-.065).lerp(Vector3(-.58,.8,-1.19),rotate))
