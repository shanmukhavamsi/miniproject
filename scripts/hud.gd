extends Control
class_name CityHUD

# Two completely independent layouts:
# - On foot: virtual joystick, run, jump, enter car
# - In vehicle: GTA-style left/right steering, brake/hold-to-reverse and accelerator
# Multitouch buttons support steering + accelerator at the same time.

var player_position:Vector3=Vector3.ZERO
var camera_yaw:float=0.0
var speed:int=0
var in_car:bool=false
var reverse_selected:bool=false
var objective:String="FIND A VEHICLE"
var move_touch:int=-1
var look_touch:int=-1
var move_vector:Vector2=Vector2.ZERO
var cam_change:Vector2=Vector2.ZERO
var button_touch:Dictionary={}
var one_shot_interact:bool=false
var one_shot_jump:bool=false
var one_shot_camera:bool=false
var one_shot_punch:bool=false
var one_shot_kick:bool=false
var one_shot_paint:bool=false
var vehicle_title:String=""
var sprint_held:bool=false
var brake_held:bool=false
var paused:bool=false
var desktop_mode:bool=false
var desktop_redraw_time:float=0.0
var fps_visible:bool=false
signal radio_import_requested
signal radio_original_requested
var radio_status:String="COASTLINE AFTERGLOW — ORIGINAL"
var district_label:String="PALM AVENUE"
var local_time_label:String="07:20"
var map_land:Array=[]
var map_roads:Array=[]
var map_parks:Array=[]
var map_beaches:Array=[]
var map_traffic:Array=[]

# Optional control-layout editor and per-device persistence.
var customize_mode:bool=false
var edit_touch:int=-1
var edit_key:String=""
var button_overrides:Dictionary={}
const LAYOUT_SAVE:String="user://coastline_custom_buttons.cfg"

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_load_layout()
	if desktop_mode and DisplayServer.get_name()!="headless":
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _process(delta:float)->void:
	if not desktop_mode or paused:
		queue_redraw()
		return
	desktop_redraw_time+=delta
	if desktop_redraw_time>=1.0/30.0:
		desktop_redraw_time=fposmod(desktop_redraw_time,1.0/30.0)
		queue_redraw()

func _scale()->float:
	return clampf(get_viewport_rect().size.y/720.0,.62,1.5)

func _default_buttons()->Dictionary:
	var s:Vector2=get_viewport_rect().size
	var u:float=_scale()
	if in_car:
		# GTA: steering arrows LEFT; brake and gas RIGHT; exit/camera upper right.
		return {
			"turn_left":Vector2(120*u,s.y-128*u),
			"turn_right":Vector2(272*u,s.y-128*u),
			"car_brake":Vector2(s.x-220*u,s.y-128*u),
			"car_gas":Vector2(s.x-88*u,s.y-128*u),
			"interact":Vector2(s.x-94*u,155*u),
			"camera":Vector2(s.x-217*u,155*u),
			"paint":Vector2(s.x-342*u,155*u),
			"pause":Vector2(s.x-35*u,35*u)
		}
	return {
		"interact":Vector2(s.x-102*u,s.y-244*u),
		"jump":Vector2(s.x-103*u,s.y-111*u),
		"sprint":Vector2(s.x-240*u,s.y-110*u),
		"punch":Vector2(s.x-232*u,s.y-243*u),
		"kick":Vector2(s.x-365*u,s.y-165*u),
		"paint":Vector2(s.x-373*u,s.y-292*u),
		"pause":Vector2(s.x-35*u,35*u)
	}

func buttons()->Dictionary:
	var s:Vector2=get_viewport_rect().size
	var defaults:Dictionary=_default_buttons()
	for key:String in defaults.keys():
		if button_overrides.has(key):
			var rel:Vector2=button_overrides[key]
			defaults[key]=Vector2(clampf(rel.x,.04,.96)*s.x,clampf(rel.y,.08,.96)*s.y)
	return defaults

func _radius(key:String)->float:
	var u:float=_scale()
	match key:
		"turn_left","turn_right":return 58*u
		"car_brake","car_gas":return 54*u
		"interact","camera":return 37*u
		"jump","sprint","punch","kick":return 43*u
		"paint":return 38*u
		"pause":return 24*u
	return 40*u

func _hit_button(p:Vector2)->String:
	var positions:Dictionary=buttons()
	for key:String in positions.keys():
		if p.distance_to(positions[key])<=_radius(key):
			return key
	return ""

func _setting_command(p:Vector2)->String:
	var s:Vector2=get_viewport_rect().size
	var u:float=_scale()
	if not customize_mode:
		if Rect2(Vector2(s.x*.5-210*u,s.y*.5-118*u),Vector2(190*u,48*u)).has_point(p):
			return "radio_import"
		if Rect2(Vector2(s.x*.5+20*u,s.y*.5-118*u),Vector2(190*u,48*u)).has_point(p):
			return "radio_original"
	if Rect2(Vector2(s.x*.5-210*u, s.y*.5+20*u),Vector2(190*u,50*u)).has_point(p):
		return "edit" if not customize_mode else "done"
	if Rect2(Vector2(s.x*.5+20*u, s.y*.5+20*u),Vector2(190*u,50*u)).has_point(p):
		return "reset"
	if Rect2(Vector2(s.x*.5-90*u,s.y*.5+86*u),Vector2(180*u,48*u)).has_point(p):
		return "resume"
	return ""

func _set_desktop_pause(value:bool)->void:
	paused=value
	_clear_holds()
	cam_change=Vector2.ZERO
	one_shot_interact=false
	one_shot_jump=false
	one_shot_punch=false
	one_shot_kick=false
	if DisplayServer.get_name()!="headless":
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

func _desktop_fullscreen()->void:
	if DisplayServer.get_name()=="headless":return
	var mode:=DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _desktop_menu_rect(index:int)->Rect2:
	var s:=get_viewport_rect().size
	var u:=_scale()
	return Rect2(Vector2(s.x*.5-155*u,s.y*.5-100*u+float(index)*55*u),Vector2(310*u,45*u))

func _desktop_input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_set_desktop_pause(not paused)
				return
			KEY_F8:
				fps_visible=not fps_visible
				return
			KEY_F11:
				_desktop_fullscreen()
				return
			KEY_ENTER:
				if paused:_set_desktop_pause(false)
				return
		if paused:return
		match event.keycode:
			KEY_C:one_shot_camera=true
			KEY_P:one_shot_punch=true
			KEY_K:one_shot_kick=true
			KEY_L:one_shot_paint=true
	elif event is InputEventMouseMotion and not paused:
		cam_change+=event.relative
	elif event is InputEventMouseButton and event.pressed:
		if paused:
			if event.button_index!=MOUSE_BUTTON_LEFT:return
			for i in range(5):
				if not _desktop_menu_rect(i).has_point(event.position):continue
				match i:
					0:_set_desktop_pause(false)
					1:radio_import_requested.emit()
					2:radio_original_requested.emit()
					3:_desktop_fullscreen()
					4:get_tree().quit()
				return
		elif event.button_index==MOUSE_BUTTON_LEFT:
			one_shot_punch=true
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			one_shot_kick=true

func _input(event:InputEvent)->void:
	if desktop_mode:
		_desktop_input(event)
		return
	if event is InputEventScreenTouch:
		var touch:InputEventScreenTouch=event
		if touch.pressed:
			if paused:
				var command:String=_setting_command(touch.position)
				match command:
					"radio_import":
						radio_import_requested.emit()
						return
					"radio_original":
						radio_original_requested.emit()
						return
					"edit":
						customize_mode=true
						return
					"done":
						customize_mode=false
						edit_touch=-1
						_save_layout()
						return
					"reset":
						button_overrides.clear()
						_save_layout()
						return
					"resume":
						customize_mode=false
						paused=false
						_clear_holds()
						return
				if customize_mode:
					var move_key:String=_hit_button(touch.position)
					if move_key!="" and move_key!="pause":
						edit_touch=touch.index
						edit_key=move_key
					return
				if _hit_button(touch.position)=="pause":
					paused=false
					_clear_holds()
				return
			var chosen:String=_hit_button(touch.position)
			if chosen!="":
				button_touch[touch.index]=chosen
				match chosen:
					"interact":one_shot_interact=true
					"jump":one_shot_jump=true
					"camera":one_shot_camera=true
					"punch":one_shot_punch=true
					"kick":one_shot_kick=true
					"paint":one_shot_paint=true
					"pause":
						paused=true
						_clear_holds()
				_refresh_holds()
			elif not in_car and touch.position.x<get_viewport_rect().size.x*.46 and touch.position.y>get_viewport_rect().size.y*.35 and move_touch<0:
				move_touch=touch.index
				_update_stick(touch.position)
			elif look_touch<0:
				look_touch=touch.index
		else:
			if touch.index==edit_touch:
				edit_touch=-1
				edit_key=""
				_save_layout()
				return
			if touch.index==move_touch:
				move_touch=-1
				move_vector=Vector2.ZERO
			if touch.index==look_touch:
				look_touch=-1
			if button_touch.has(touch.index):
				button_touch.erase(touch.index)
				_refresh_holds()
	elif event is InputEventScreenDrag:
		var drag:InputEventScreenDrag=event
		if customize_mode and drag.index==edit_touch and edit_key!="":
			var s:Vector2=get_viewport_rect().size
			button_overrides[edit_key]=Vector2(
				clampf(drag.position.x/s.x,.04,.96),
				clampf(drag.position.y/s.y,.08,.96)
			)
		elif not paused and drag.index==move_touch and not in_car:
			_update_stick(drag.position)
		elif not paused and drag.index==look_touch:
			cam_change+=drag.relative
	elif event is InputEventMouseMotion:
		if not paused and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			cam_change+=event.relative
	elif event is InputEventKey:
		var key:InputEventKey=event
		if key.pressed and not key.echo:
			if key.keycode==KEY_ESCAPE:
				paused=not paused
				customize_mode=false
				if paused:_clear_holds()
			elif key.keycode==KEY_C:
				one_shot_camera=true
			elif key.keycode==KEY_P:
				one_shot_punch=true
			elif key.keycode==KEY_K:
				one_shot_kick=true
			elif key.keycode==KEY_L:
				one_shot_paint=true

func _load_layout()->void:
	var config:=ConfigFile.new()
	if config.load(LAYOUT_SAVE)!=OK:return
	for key:String in config.get_section_keys("button_positions"):
		var pos:Variant=config.get_value("button_positions",key)
		if pos is Vector2:
			button_overrides[key]=pos

func _save_layout()->void:
	var config:=ConfigFile.new()
	for key:String in button_overrides.keys():
		config.set_value("button_positions",key,button_overrides[key])
	config.save(LAYOUT_SAVE)

func _clear_holds()->void:
	button_touch.clear()
	move_touch=-1
	look_touch=-1
	move_vector=Vector2.ZERO
	sprint_held=false
	brake_held=false

func _refresh_holds()->void:
	sprint_held=_button_down("sprint")
	brake_held=_button_down("car_brake")

func _button_down(button_name:String)->bool:
	for value:Variant in button_touch.values():
		if value==button_name:return true
	return false

func _update_stick(p:Vector2)->void:
	var s:Vector2=get_viewport_rect().size
	var u:float=_scale()
	var center:=Vector2(126*u,s.y-124*u)
	move_vector=(p-center)/(67*u)
	if move_vector.length()>1.0:
		move_vector=move_vector.normalized()

func get_move_vector()->Vector2:
	var keyboard:Vector2=Input.get_vector("move_left","move_right","move_forward","move_back")
	if not in_car:
		return keyboard if keyboard.length()>move_vector.length() else move_vector

	# Vehicle direction is independent of the virtual walking joystick.
	# Brake hold is converted to reverse only once the vehicle has stopped.
	var steer:float=0.0
	if _button_down("turn_left"):steer-=1.0
	if _button_down("turn_right"):steer+=1.0
	if absf(keyboard.x)>absf(steer):steer=keyboard.x
	var accelerator:bool=_button_down("car_gas") or Input.is_action_pressed("move_forward")
	brake_held=_button_down("car_brake") or Input.is_action_pressed("move_back") or (not desktop_mode and Input.is_action_pressed("jump"))
	var throttle:float=0.0
	if accelerator and not brake_held:
		throttle=-1.0
	return Vector2(steer,throttle)

func take_paint()->bool:
	var fired:bool=one_shot_paint
	one_shot_paint=false
	return fired

func take_punch()->bool:
	var fired:bool=one_shot_punch
	one_shot_punch=false
	return fired

func take_kick()->bool:
	var fired:bool=one_shot_kick
	one_shot_kick=false
	return fired

func take_look_delta()->Vector2:
	var change:Vector2=cam_change
	cam_change=Vector2.ZERO
	return change

func take_interact()->bool:
	var fired:bool=one_shot_interact or Input.is_action_just_pressed("interact")
	one_shot_interact=false
	return fired

func take_jump()->bool:
	var fired:bool=one_shot_jump or Input.is_action_just_pressed("jump")
	one_shot_jump=false
	return fired

func take_camera_toggle()->bool:
	var fired:bool=one_shot_camera
	one_shot_camera=false
	return fired

func _draw()->void:
	var s:Vector2=get_viewport_rect().size
	var u:float=_scale()
	var font:Font=ThemeDB.fallback_font
	if map_land.is_empty():
		_draw_minimap(Vector2(112*u,111*u),84*u,u)
	else:
		CityMapHUD.draw_radar(self,Vector2(112*u,111*u),84*u,u,player_position,camera_yaw,map_land,map_roads,map_parks,map_beaches,map_traffic)
		draw_string(font,Vector2(38*u,211*u),local_time_label+"  |  "+district_label,HORIZONTAL_ALIGNMENT_LEFT,-1,int(12*u),Color("#e4f9e3"))
	if desktop_mode:
		var caption_text:String="ARROWS Move  SHIFT Run  SPACE Jump  E Enter" if not in_car else "UP Gas  DOWN Brake / Reverse  LEFT RIGHT Steer  E Exit"
		draw_rect(Rect2(Vector2(18*u,s.y-84*u),Vector2(472*u,57*u)),Color(.02,.075,.085,.78))
		draw_string(font,Vector2(30*u,s.y-62*u),caption_text,HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*u),Color("e5eae0"))
		var extra:String="MOUSE  Look   LMB  Punch   RMB  Kick   ESC  Pause" if not in_car else "MOUSE  Look   C  Camera   L  Paint   ESC  Pause"
		draw_string(font,Vector2(30*u,s.y-39*u),extra,HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*u),Color("e5eae0"))
	else:
		var base:Dictionary=buttons()

		if not in_car:
			var center:Vector2=Vector2(126*u,s.y-124*u)
			_circle_ui(center,78*u,Color(.12,.15,.13,.25),Color(.95,.95,.89,.45),3*u)
			_circle_ui(center+move_vector*66*u,30*u,Color(.58,.71,.73,.55),Color(.94,.96,.89,.52),3*u)

		for key:String in base.keys():
			var pos:Vector2=base[key]
			var active:bool=_button_down(key)
			var bgcolor:Color=Color(.20,.16,.12,.60) if not active else Color(.34,.58,.43,.82)
			_circle_ui(pos,_radius(key),bgcolor,Color(.06,.07,.08,.86),4*u)
			match key:
				"turn_left":_draw_steer_arrow(pos,-1,u)
				"turn_right":_draw_steer_arrow(pos,1,u)
				"car_gas":_draw_pedal(pos,u,true)
				"car_brake":
					_draw_pedal(pos,u,false)
					_draw_center_text(pos+Vector2(0,38*u),"BRAKE / REV",10*u)
				"pause":_draw_center_text(pos,"II",19*u)
				"interact":_draw_center_text(pos,"EXIT" if in_car else "CAR",16*u)
				"camera":_draw_center_text(pos,"CAM",15*u)
				"jump":_draw_center_text(pos,"JUMP",16*u)
				"sprint":_draw_center_text(pos,"RUN",16*u)
				"punch":_draw_center_text(pos,"PUNCH",12*u)
				"kick":_draw_center_text(pos,"KICK",15*u)
				"paint":_draw_center_text(pos,"PAINT",13*u)
	var head_rect:=Rect2(Vector2(s.x*.5-174*u,12*u),Vector2(348*u,57*u))
	draw_rect(head_rect,Color(.02,.075,.085,.68))
	draw_string(font,head_rect.position+Vector2(13*u,22*u),"COASTLINE CITY HD / "+("DRIVING" if in_car else "ON FOOT"),HORIZONTAL_ALIGNMENT_LEFT,-1,int(15*u),Color("addfcb"))
	draw_string(font,head_rect.position+Vector2(13*u,47*u),objective,HORIZONTAL_ALIGNMENT_LEFT,-1,int(17*u),Color("fffcf1"))
	if in_car and vehicle_title!="":
		draw_string(font,Vector2(s.x*.5-156*u,97*u),vehicle_title.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*u),Color("f7edcf"))
	if in_car:
		var meter:Vector2=Vector2(s.x*.5,s.y-93*u)
		_circle_ui(meter,53*u,Color(.03,.08,.09,.66),Color(.80,.87,.79,.48),2*u)
		draw_string(font,meter+Vector2(-36*u,6*u),str(speed),HORIZONTAL_ALIGNMENT_LEFT,-1,int(29*u),Color("fbfff5"))
		draw_string(font,meter+Vector2(-24*u,27*u),"KM/H",HORIZONTAL_ALIGNMENT_LEFT,-1,int(11*u),Color("b3d2ca"))
		draw_string(font,meter+Vector2(-7*u,-22*u),"R" if reverse_selected else "D",HORIZONTAL_ALIGNMENT_LEFT,-1,int(17*u),Color("f9b054") if reverse_selected else Color("b3e6b0"))
	elif not desktop_mode:
		var caption:Rect2=Rect2(Vector2(20*u,s.y-45*u),Vector2(255*u,30*u))
		draw_rect(caption,Color(.02,.08,.09,.53))
		draw_string(font,caption.position+Vector2(10*u,21*u),district_label+" | "+local_time_label,HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*u),Color("e5eae0"))
	if desktop_mode and fps_visible:
		draw_rect(Rect2(Vector2(s.x-140*u,12*u),Vector2(128*u,39*u)),Color(.02,.075,.085,.78))
		draw_string(font,Vector2(s.x-132*u,37*u),"%d FPS"%Engine.get_frames_per_second(),HORIZONTAL_ALIGNMENT_LEFT,-1,int(18*u),Color("b3e6b0"))
	if paused:
		if desktop_mode:_draw_desktop_settings(s,u,font)
		else:_draw_settings(s,u,font)

func _draw_desktop_settings(s:Vector2,u:float,font:Font)->void:
	draw_rect(Rect2(Vector2.ZERO,s),Color(.02,.04,.05,.76))
	_draw_center_text(Vector2(s.x*.5,s.y*.5-152*u),"COASTLINE CITY HD",31*u)
	_draw_center_text(Vector2(s.x*.5,s.y*.5-120*u),"DESKTOP EDITION • PAUSED",16*u)
	var labels:Array[String]=["RESUME  [ESC / ENTER]","IMPORT LOCAL MP3","DEFAULT RADIO","FULLSCREEN  [F11]","QUIT GAME"]
	for i in range(labels.size()):
		var rect:=_desktop_menu_rect(i)
		var hover:=rect.has_point(get_viewport().get_mouse_position())
		draw_rect(rect,Color(.19,.47,.40,.98) if hover else Color(.10,.19,.23,.95))
		draw_rect(rect,Color(.66,.83,.76,.52),false,1*u)
		_draw_center_text(rect.get_center(),labels[i],17*u)
	_draw_center_text(Vector2(s.x*.5,s.y*.5+190*u),radio_status,13*u)
	draw_string(font,Vector2(26*u,s.y-35*u),"Hero & NPC animation source: vinish.dev (CC BY 4.0) | CC0 NPCs, cars & buildings: mint.gg | PBR: ambientCG",HORIZONTAL_ALIGNMENT_LEFT,-1,int(12*u),Color("bfcfc7"))

func _draw_settings(s:Vector2,u:float,font:Font)->void:
	draw_rect(Rect2(Vector2.ZERO,s),Color(.02,.04,.05,.42) if customize_mode else Color(.02,.04,.05,.63))
	var header:String="DRAG CONTROL BUTTONS" if customize_mode else "PAUSED — CONTROL SETTINGS"
	draw_string(font,Vector2(s.x*.5-177*u,s.y*.5-35*u),header,HORIZONTAL_ALIGNMENT_LEFT,-1,int(25*u),Color("fbfbec"))
	if customize_mode:
		draw_string(font,Vector2(s.x*.5-220*u,s.y*.5-6*u),"MOVE LEFT / RIGHT, GAS AND BRAKE TO YOUR PREFERRED POSITIONS",HORIZONTAL_ALIGNMENT_LEFT,-1,int(12*u),Color("d6e9dc"))
	if not customize_mode:
		var radio_left:Rect2=Rect2(Vector2(s.x*.5-210*u,s.y*.5-118*u),Vector2(190*u,48*u))
		var radio_right:Rect2=Rect2(Vector2(s.x*.5+20*u,s.y*.5-118*u),Vector2(190*u,48*u))
		draw_rect(radio_left,Color(.22,.32,.48,.95))
		draw_rect(radio_right,Color(.25,.31,.38,.95))
		_draw_center_text(radio_left.get_center(),"IMPORT MP3",16*u)
		_draw_center_text(radio_right.get_center(),"DEFAULT RADIO",15*u)
		_draw_center_text(Vector2(s.x*.5,s.y*.5+155*u),radio_status,13*u)
	var left:Rect2=Rect2(Vector2(s.x*.5-210*u,s.y*.5+20*u),Vector2(190*u,50*u))
	var right:Rect2=Rect2(Vector2(s.x*.5+20*u,s.y*.5+20*u),Vector2(190*u,50*u))
	var bottom:Rect2=Rect2(Vector2(s.x*.5-90*u,s.y*.5+86*u),Vector2(180*u,48*u))
	draw_rect(left,Color(.17,.41,.35,.95))
	draw_rect(right,Color(.27,.30,.32,.95))
	draw_rect(bottom,Color(.28,.37,.42,.93))
	_draw_center_text(left.get_center(),"DONE" if customize_mode else "EDIT BUTTONS",17*u)
	_draw_center_text(right.get_center(),"RESET DEFAULT",17*u)
	_draw_center_text(bottom.get_center(),"RESUME GAME",16*u)
	draw_string(font,Vector2(26*u,s.y-35*u),"Hero & NPC animation source: vinish.dev (CC BY 4.0) | CC0 NPCs, cars & buildings: mint.gg | PBR: ambientCG",HORIZONTAL_ALIGNMENT_LEFT,-1,int(12*u),Color("bfcfc7"))

func _draw_steer_arrow(p:Vector2,dir_:int,u:float)->void:
	# White arrow shape with dark circular boundary, based on reference controls.
	var arrow:=PackedVector2Array()
	for point:Vector2 in [Vector2(-27,-12),Vector2(0,-12),Vector2(0,-26),Vector2(28,0),Vector2(0,26),Vector2(0,12),Vector2(-27,12)]:
		arrow.append(p+Vector2(point.x*dir_,point.y)*u)
	draw_colored_polygon(arrow,Color("fafaf3"))
	draw_polyline(arrow,Color(.05,.08,.10,.85),2*u,true)

func _draw_pedal(p:Vector2,u:float,accelerator:bool)->void:
	var width_:float=33*u if accelerator else 47*u
	var height_:float=64*u if accelerator else 43*u
	var rect:=Rect2(p-Vector2(width_,height_)*.5,Vector2(width_,height_))
	draw_rect(rect,Color("ecefeb"))
	draw_rect(rect,Color("101514"),false,2*u)
	if accelerator:
		for j in range(4):
			draw_circle(p+Vector2(0,(-21+j*14)*u),3.2*u,Color(.12,.17,.16,.87))
	else:
		for j in range(3):
			draw_line(p+Vector2(-15*u,(-12+j*12)*u),p+Vector2(15*u,(-12+j*12)*u),Color(.15,.18,.19,.83),3*u)

func _draw_center_text(p:Vector2,label:String,size_:float)->void:
	var size_i:int=int(size_)
	draw_string(ThemeDB.fallback_font,p+Vector2(-label.length()*size_*.29,size_*.35),label,HORIZONTAL_ALIGNMENT_LEFT,-1,size_i,Color("fafffa"))

func _circle_ui(p:Vector2,r:float,fill:Color,outline:Color,width_:float=2.5)->void:
	draw_circle(p,r,fill)
	draw_arc(p,r,0,TAU,48,outline,width_,true)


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
