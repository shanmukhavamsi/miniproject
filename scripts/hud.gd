extends Control
class_name CityHUD

var player_position:Vector3=Vector3.ZERO
var camera_yaw:float=0
var speed:int=0
var in_car:bool=false
var objective:String="FIND A VEHICLE"
var move_touch:int=-1
var look_touch:int=-1
var look_anchor:Vector2
var move_vector:Vector2=Vector2.ZERO
var cam_change:Vector2=Vector2.ZERO
var button_touch:Dictionary={}
var one_shot_interact:bool=false
var one_shot_jump:bool=false
var sprint_held:bool=false
var brake_held:bool=false
var paused:bool=false

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(_delta:float)->void:
	queue_redraw()

func buttons()->Dictionary:
	var s:Vector2=get_viewport_rect().size
	var u:float=clampf(s.y/720.0,.60,1.32)
	return {
		"interact":Vector2(s.x-210*u,s.y-210*u),
		"jump":Vector2(s.x-96*u,s.y-218*u),
		"sprint":Vector2(s.x-278*u,s.y-91*u),
		"brake":Vector2(s.x-187*u,s.y-90*u),
		"gas":Vector2(s.x-93*u,s.y-87*u),
		"pause":Vector2(s.x-38*u,39*u)
	}

func _input(event:InputEvent)->void:
	if event is InputEventScreenTouch:
		var touch:InputEventScreenTouch=event
		var size_:Vector2=get_viewport_rect().size
		if touch.pressed:
			var chosen:String=_hit_button(touch.position)
			if chosen!="":
				button_touch[touch.index]=chosen
				if chosen=="interact":one_shot_interact=true
				if chosen=="jump":one_shot_jump=true
				if chosen=="sprint":sprint_held=true
				if chosen=="brake":brake_held=true
				if chosen=="pause":paused=not paused
			elif touch.position.x<size_.x*.46 and touch.position.y>size_.y*.34 and move_touch<0:
				move_touch=touch.index
				_update_stick(touch.position)
			elif look_touch<0:
				look_touch=touch.index
				look_anchor=touch.position
		else:
			if touch.index==move_touch:
				move_touch=-1
				move_vector=Vector2.ZERO
			if touch.index==look_touch:look_touch=-1
			if button_touch.has(touch.index):
				var b:String=button_touch[touch.index]
				if b=="sprint":sprint_held=false
				if b=="brake":brake_held=false
				button_touch.erase(touch.index)
	if event is InputEventScreenDrag:
		var drag:InputEventScreenDrag=event
		if drag.index==move_touch:_update_stick(drag.position)
		elif drag.index==look_touch:cam_change+=drag.relative
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		cam_change+=event.relative
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:paused=not paused

func _hit_button(p:Vector2)->String:
	var bs:Dictionary=buttons()
	var u:float=clampf(get_viewport_rect().size.y/720.0,.62,1.32)
	for k in bs.keys():
		if p.distance_to(bs[k])<43*u:return k
	return ""

func _update_stick(p:Vector2)->void:
	var s:Vector2=get_viewport_rect().size
	var u:float=clampf(s.y/720.0,.60,1.32)
	var center:=Vector2(118*u,s.y-110*u)
	move_vector=(p-center)/(64*u)
	if move_vector.length()>1:move_vector=move_vector.normalized()

func get_move_vector()->Vector2:
	var keyboard:Vector2=Input.get_vector("move_left","move_right","move_forward","move_back")
	var mobile:Vector2=move_vector
	if in_car:
		if _button_down("gas"):mobile.y=-1
		if brake_held:mobile.y=1
	return keyboard if keyboard.length()>mobile.length() else mobile

func _button_down(key:String)->bool:
	for value in button_touch.values():
		if value==key:return true
	return false

func take_look_delta()->Vector2:
	var d:Vector2=cam_change
	cam_change=Vector2.ZERO
	return d

func take_interact()->bool:
	var fired:bool=one_shot_interact or Input.is_action_just_pressed("interact")
	one_shot_interact=false
	return fired

func take_jump()->bool:
	var fired:bool=one_shot_jump or Input.is_action_just_pressed("jump")
	one_shot_jump=false
	return fired

func _draw()->void:
	var s:Vector2=get_viewport_rect().size
	var u:float=clampf(s.y/720.0,.6,1.32)
	var font:Font=ThemeDB.fallback_font
	_draw_minimap(Vector2(104*u,112*u),83*u,u)
	var center:Vector2=Vector2(118*u,s.y-110*u)
	_circle_ui(center,73*u,Color(.05,.12,.17,.26),Color(.77,.91,.94,.2))
	_circle_ui(center+move_vector*63*u,25*u,Color(.70,.87,.94,.30),Color(.9,1,1,.38))
	var bs:Dictionary=buttons()
	for key in ["interact","jump","sprint","brake","gas","pause"]:
		var active:bool=_button_down(key)
		var fill:Color=Color(.16,.31,.38,.42) if not active else Color(.26,.77,.63,.72)
		_circle_ui(bs[key],(22 if key=="pause" else 41)*u,fill,Color(.8,.97,1,.47))
		var name_:String=""
		match key:
			"interact":name_="EXIT" if in_car else "CAR"
			"jump":name_="HOP" if not in_car else "HORN"
			"sprint":name_="RUN" if not in_car else "STEER"
			"brake":name_="STOP"
			"gas":name_="GAS" if in_car else "HIT"
			"pause":name_="II"
		var fs:int=int(16*u)
		draw_string(font,bs[key]+Vector2(-name_.length()*fs*.29,fs*.36),name_,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("f3faf6"))
	draw_rect(Rect2(Vector2(s.x*.5-149*u,16*u),Vector2(298*u,55*u)),Color(.015,.10,.14,.57))
	draw_string(font,Vector2(s.x*.5-133*u,36*u),"COASTLINE CITY / FREEROAM",HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*u),Color("95e4bf"))
	draw_string(font,Vector2(s.x*.5-133*u,59*u),objective,HORIZONTAL_ALIGNMENT_LEFT,-1,int(18*u),Color("f3efe5"))
	draw_rect(Rect2(Vector2(20*u,s.y-48*u),Vector2(290*u,31*u)),Color(.012,.08,.12,.57))
	draw_string(font,Vector2(34*u,s.y-28*u),"PALM AVENUE  |  THE COAST 98.4",HORIZONTAL_ALIGNMENT_LEFT,-1,int(15*u),Color("ebede1"))
	if in_car:
		var base:Vector2=Vector2(s.x*.5,s.y-75*u)
		_circle_ui(base,49*u,Color(.05,.12,.16,.62),Color(.7,.94,.86,.42))
		draw_string(font,base+Vector2(-29*u,5*u),str(speed),HORIZONTAL_ALIGNMENT_LEFT,-1,int(28*u),Color("f1fbf2"))
		draw_string(font,base+Vector2(-21*u,22*u),"KM/H",HORIZONTAL_ALIGNMENT_LEFT,-1,int(10*u),Color("b2edce"))
	if paused:
		draw_rect(Rect2(Vector2.ZERO,s),Color(.015,.04,.07,.53))
		draw_string(font,Vector2(s.x*.5-65*u,s.y*.5),"PAUSED",HORIZONTAL_ALIGNMENT_LEFT,-1,int(36*u),Color.WHITE)
		draw_string(font,Vector2(s.x*.5-125*u,s.y*.5+42*u),"TAP II OR PRESS ESC TO RESUME",HORIZONTAL_ALIGNMENT_LEFT,-1,int(16*u),Color("bbd6d7"))
		draw_string(font,Vector2(25*u,s.y-45*u),"3D models: Casual Man and Street Runner by vinish.dev - CC BY 4.0",HORIZONTAL_ALIGNMENT_LEFT,-1,int(13*u),Color("cbe0d7"))
		draw_string(font,Vector2(25*u,s.y-25*u),"CC0 cars, buildings: mint.gg | CC0 surface materials: ambientCG.com",HORIZONTAL_ALIGNMENT_LEFT,-1,int(12*u),Color("adc5bc"))

func _circle_ui(p:Vector2,r:float,fill:Color,outline:Color)->void:
	draw_circle(p,r,fill)
	draw_arc(p,r,0,TAU,50,outline,2.5,true)

func _draw_minimap(center:Vector2,r:float,u:float)->void:
	_circle_ui(center,r,Color("1a3039"),Color("9adebe"))
	var road:Color=Color("557b82")
	var scale_:float=.7*u
	for index in range(-2,3):
		var offset:float=float(index)*78
		var xx:float=(offset-player_position.x)*scale_
		var zz:float=(offset-player_position.z)*scale_
		if absf(xx)<r-7:draw_line(center+Vector2(xx,-r*.75),center+Vector2(xx,r*.75),road,9*u,true)
		if absf(zz)<r-7:draw_line(center+Vector2(-r*.75,zz),center+Vector2(r*.75,zz),road,9*u,true)
	_circle_ui(center,4.6*u,Color("fff5c4"),Color("24485a"))
	var arrow:=PackedVector2Array([center+Vector2(0,-13*u),center+Vector2(-6*u,7*u),center+Vector2(6*u,7*u)])
	draw_colored_polygon(arrow,Color("fbfcf7"))
	draw_arc(center,r+8*u,PI*.18,PI*.87,25,Color("3ed2a4"),5*u,true)
	draw_arc(center,r+8*u,PI*.94,PI*1.68,25,Color("7a9cf2"),5*u,true)
	draw_string(ThemeDB.fallback_font,center+Vector2(-6*u,-r-11*u),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,int(15*u),Color("d0edf5"))
