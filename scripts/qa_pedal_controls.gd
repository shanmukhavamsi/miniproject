extends SceneTree

func _initialize()->void:
	call_deferred("_run")

func fail(reason:String)->void:
	push_error("PEDAL QA FAILED: "+reason)
	quit(1)

func _run()->void:
	var scene:=Node3D.new()
	root.add_child(scene)
	var hud:=CityHUD.new()
	root.add_child(hud)
	hud.in_car=true
	if hud.buttons().has("reverse"):
		fail("Separate reverse button still present")
		return
	hud.button_touch[1]="car_gas"
	if hud.get_move_vector().y!=-1.0 or hud.brake_held:
		fail("Gas does not request forward")
		return
	hud.button_touch[2]="car_brake"
	if not hud.get_move_vector().is_zero_approx() or not hud.brake_held:
		fail("Brake does not take priority over gas")
		return
	var car:=CityVehicle.new()
	scene.add_child(car)
	car.driven=true
	await physics_frame
	car.speed=9.0
	var started:Vector3=car.position
	for i:int in range(15):
		car.tick_pedal_drive(1.0/60,Vector2.ZERO,true)
		await physics_frame
		if car.speed<0:
			fail("Brake reversed before forward speed was stopped")
			return
	if car.speed>=9.0:
		fail("Brake did not slow moving vehicle")
		return
	for i:int in range(100):
		car.tick_pedal_drive(1.0/60,Vector2.ZERO,true)
		await physics_frame
	if car.speed>-.5 or not car.brake_reverse_ready() or car.position.z<=started.z:
		fail("Hold brake did not engage reverse")
		return
	for i:int in range(120):
		car.tick_pedal_drive(1.0/60,Vector2(0,-1),false)
		await physics_frame
	if car.speed<1.0 or car.brake_reverse_ready():
		fail("Gas did not restore forward drive")
		return
	car.speed=0.0
	for i:int in range(8):
		car.tick_pedal_drive(1.0/60,Vector2.ZERO,true)
		await physics_frame
	if car.speed<-.01:
		fail("Short brake tap engages reverse")
		return
	car.tick_pedal_drive(1.0/60,Vector2.ZERO,false)
	if car.brake_reverse_ready():
		fail("Release did not reset brake hold")
		return
	print("PEDAL QA PASSED: no R button; brake then hold to reverse, gas returns drive")
	quit(0)
