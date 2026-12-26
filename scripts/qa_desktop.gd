extends SceneTree
func _initialize()->void:
	call_deferred("_test")
func check(v:bool, label:String)->bool:
	if not v:push_error("DESKTOP QA FAILED: "+label)
	else:print("PASS ",label)
	return v
func _test()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+40000
	while not game.startup_complete and Time.get_ticks_msec()<deadline:
		await process_frame
	if not check(game.startup_complete,"startup"):quit(1);return
	for i in range(90):await physics_frame
	var hud:CityHUD=game.hud
	var ok:=check(hud.desktop_mode,"desktop HUD") and check(game.player.character_state["animator"].current_animation!="","hero animation") and check(game.pedestrians.size()==63,"63 NPC identities") and check(game.fleet.size()==18,"18 vehicles")
	var key:=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.pressed=true
	hud._input(key)
	ok=check(hud.paused,"Escape pause") and ok
	hud._input(key)
	ok=check(not hud.paused,"Escape resume") and ok
	for action:String in ["move_forward","move_back","move_left","move_right"]:
		var events:=InputMap.action_get_events(action)
		ok=check(events.size()==1 and events[0] is InputEventKey and events[0].physical_keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT],"Arrow-only "+action) and ok
	var move:=InputEventMouseMotion.new()
	move.relative=Vector2(100,-20)
	hud._input(move)
	ok=check(hud.take_look_delta().is_equal_approx(Vector2(100,-20)),"mouse camera") and ok
	Input.action_press("move_forward")
	ok=check(hud.get_move_vector().y<-.9,"UP forward") and ok
	Input.action_release("move_forward")
	hud.in_car=true
	Input.action_press("move_back")
	hud.get_move_vector()
	ok=check(hud.brake_held,"DOWN brake / hold reverse") and ok
	Input.action_release("move_back")
	hud.in_car=false
	game.driving_radio.update_mode(true,false)
	ok=check(game.driving_radio.playlist.size()==21,"21 original private MP3 segments") and ok
	print("DESKTOP QA ", "PASSED" if ok else "FAILED")
	quit(0 if ok else 1)
