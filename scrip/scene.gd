extends Node3D

@export var  startTime =6
@export var  dayLengthInSeconds:int=24*5;

@export var morningColorTop:Color = Color("8c83f6ff")
@export var morningColorHorizon:Color=Color("dd8732ff")

@export var dayColorTop:Color= Color("2840ffff")
@export var dayColorHorizon:Color=Color("3a78ffff")

@export var afternoonColorTop:Color =Color("ec6064ff")
@export var afternoonColorHorizon:Color=Color("f9cf78ff")

@export var nightColorTop:Color=Color("0a21a2ff")
@export var nightColorHorizon:Color=Color("b26bceff")

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var dayDuration =24
var dayColorList=[
	{"top":morningColorTop,"horizon":morningColorHorizon,"startTime":6},
	{"top":dayColorTop,"horizon":dayColorHorizon,"startTime":8},
	{"top":afternoonColorTop,"horizon":afternoonColorHorizon,"startTime":18},
	{"top":nightColorTop,"horizon":nightColorHorizon,"startTime":20},
]
var currentDayState =0
var durationMultiplier =1

func _ready() -> void:
	_change_duration()
	
	_set_sun()
	
	_set_current_state()
	
	_refresh_day_state()
	
	_day_change_animation()


func _change_duration():
	durationMultiplier=dayLengthInSeconds/24
	animation_player.speed_scale =1.0/durationMultiplier

func _set_sun():
	animation_player.play("day night")
	animation_player.seek(startTime)

func _set_current_state():
	for i in dayColorList.size():
		if startTime < dayColorList[i].startTime:
			currentDayState=i-1
			return

func _refresh_day_state():
	var newState=false
	
	for i in dayColorList.size():
		var sameState=i==currentDayState
		if not sameState and animation_player.current_animation_position>dayColorList[i].startTime:
			currentDayState=i
			newState=true
	
	if newState:
		_day_change_animation()
	
func _day_change_animation():
	var topColor=dayColorList[currentDayState]["top"]
	var horizonColor= dayColorList[currentDayState]["horizon"]
	var tween=create_tween()
	
	var duration =durationMultiplier
	
	tween.tween_property(world_environment,"environment:sky:sky_material:sky_top_color",topColor,duration)
	tween.parallel()
	tween.tween_property(world_environment,"environment:sky:sky_material:sky_horizon_color",horizonColor,duration)
	tween.parallel()
	tween.tween_property(world_environment,"environment:sky:sky_material:ground_bottom_color",topColor,duration)
	tween.parallel()
	tween.tween_property(world_environment,"environment:sky:sky_material:ground_horizon_color",horizonColor,duration)
	
func _process(delta: float) -> void:
	_refresh_day_state()
