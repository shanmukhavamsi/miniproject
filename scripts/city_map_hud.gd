extends RefCounted
class_name CityMapHUD

# Orthographic, north-up radar drawn from the exact world geometry, not a
# decorative grid. Rectangles use the world's X/Z coordinates.
const WATER=Color("#224a63")
const LAND=Color("#808d89")
const GREEN=Color("#548064")
const ROAD=Color("#374451")
const ROAD_EDGE=Color("#b8b9ad")
const BEACHSAND=Color("#d5ba8e")

static func _world_to_view(world:Rect2,view:Rect2,value:Rect2)->Rect2:
	var clipped:Rect2=value.intersection(world)
	if not clipped.has_area():return Rect2()
	return Rect2(view.position+(clipped.position-world.position)/world.size*view.size,clipped.size/world.size*view.size)

static func _draw_rects(canvas:Control,world:Rect2,view:Rect2,rects:Array,fill:Color)->void:
	for value:Variant in rects:
		if value is Rect2:
			var pixel:Rect2=_world_to_view(world,view,value)
			if pixel.has_area():canvas.draw_rect(pixel,fill)

static func draw_radar(canvas:Control,center:Vector2,r:float,u:float,world_position:Vector3,yaw:float,land:Array,roads:Array,parks:Array,beaches:Array,traffic:Array=[])->void:
	var size:float=r*1.84
	var view:=Rect2(center-Vector2.ONE*size*.5,Vector2.ONE*size)
	var world_center:=Vector2(world_position.x,world_position.z)
	var world:=Rect2(world_center-Vector2.ONE*112,Vector2.ONE*224)
	canvas.draw_rect(view.grow(6*u),Color(.022,.047,.058,.88))
	canvas.draw_rect(view,WATER)
	_draw_rects(canvas,world,view,land,LAND)
	_draw_rects(canvas,world,view,parks,GREEN)
	_draw_rects(canvas,world,view,beaches,BEACHSAND)
	_draw_rects(canvas,world,view,roads,ROAD_EDGE)
	for value:Variant in roads:
		if value is Rect2:
			var narrow:Rect2=value.grow(-.9)
			var pixel:Rect2=_world_to_view(world,view,narrow)
			if pixel.has_area():canvas.draw_rect(pixel,ROAD)
	for value:Variant in traffic:
		if not (value is Vector3):continue
		var p:=Vector2(value.x,value.z)
		if world.has_point(p):
			var pp:Vector2=view.position+(p-world.position)/world.size*view.size
			canvas.draw_circle(pp,2.1*u,Color("#f3b864"))
	var marker:=PackedVector2Array()
	# Player facing uses Godot -Z forward; the camera yaw follows that heading.
	for v:Vector2 in [Vector2(0,-13),Vector2(-7,7),Vector2(0,4),Vector2(7,7)]:
		marker.append(center+v.rotated(-yaw)*u)
	canvas.draw_colored_polygon(marker,Color("#fff4d2"))
	canvas.draw_rect(view,Color("#b4e0d3"),false,2*u)
	canvas.draw_string(ThemeDB.fallback_font,center+Vector2(-5,-r-7)*u,"N",HORIZONTAL_ALIGNMENT_LEFT,-1,int(13*u),Color("#dff6f1"))
