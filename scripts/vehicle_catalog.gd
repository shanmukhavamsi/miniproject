extends RefCounted
class_name VehicleCatalog

# All 13 approved CC0 models + the original two approved sedans.
# Original GLB maps are never replaced; paint variants replace only the
# diffuse texture while preserving its normal and metallic/roughness maps.
const COLOR_KEYS:Array[String]=["original","ruby","ocean","forest","sunset","pearl","midnight"]
const COLOR_NAMES:Dictionary={
 "original":"Original","ruby":"Ruby Red","ocean":"Ocean Blue",
 "forest":"Forest Green","sunset":"Sunset Orange",
 "pearl":"Pearl White","midnight":"Midnight Black"
}
const FLEET:Array[Dictionary]=[
 {"key":"green_sedan","name":"Coastline Green Sedan","kind":"car","length":4.60,"width":1.86,"height":1.50,"speed":28.0,"accel":14.0},
 {"key":"black_sedan","name":"Executive Black Sedan","kind":"car","length":4.70,"width":1.88,"height":1.48,"speed":27.0,"accel":13.0},
 {"key":"silver_sedan_car","name":"Realistic Silver Sedan","kind":"car","length":4.50,"width":1.97,"height":1.48,"speed":29.0,"accel":14.0},
 {"key":"black_suv","name":"Black Family SUV","kind":"car","length":4.95,"width":2.20,"height":2.18,"speed":25.0,"accel":12.0},
 {"key":"black_crossover_suv","name":"Black Crossover SUV","kind":"car","length":4.72,"width":2.21,"height":1.69,"speed":27.0,"accel":12.5},
 {"key":"blue_pickup_truck","name":"Off-Road Blue Pickup","kind":"car","length":5.38,"width":2.31,"height":2.20,"speed":27.0,"accel":12.0},
 {"key":"yellow_taxi_cab","name":"Yellow City Taxi","kind":"car","length":4.55,"width":1.99,"height":1.69,"speed":25.0,"accel":13.0},
 {"key":"blue_sport_bike_motorcycle","name":"Blue Sports Motorcycle","kind":"bike","length":2.23,"width":.90,"height":1.51,"speed":38.0,"accel":22.0},
 {"key":"black_cruiser_motorcycle","name":"Classic Black Cruiser","kind":"bike","length":2.48,"width":1.02,"height":1.40,"speed":31.0,"accel":18.0},
 {"key":"cafe_racer_motorcycle","name":"Classic Cafe Racer","kind":"bike","length":2.30,"width":1.05,"height":1.49,"speed":34.0,"accel":20.0},
 {"key":"blue_motocross_bike","name":"Blue Motocross Dirtbike","kind":"bike","length":2.28,"width":.95,"height":1.57,"speed":32.0,"accel":23.0},
 {"key":"city_transit_bus","name":"City Transit Bus","kind":"bus","length":10.7,"width":3.15,"height":4.04,"speed":16.0,"accel":5.0},
 {"key":"indian_state_transport_bus","name":"Indian State Transport Bus","kind":"bus","length":11.4,"width":3.1,"height":3.70,"speed":15.0,"accel":4.8},
 {"key":"coach_tour_bus","name":"Touring Coach Bus","kind":"bus","length":12.1,"width":2.64,"height":4.1,"speed":17.0,"accel":5.3},
 {"key":"luxury_sleeper_bus","name":"Luxury Sleeper Coach","kind":"bus","length":12.3,"width":2.9,"height":4.55,"speed":15.5,"accel":4.6},
]
# Input glTF local Y boundaries; all models use ~1.9 model units length.
const MIN_Y:Dictionary={
 "green_sedan":-.308,"black_sedan":-.310,
 "silver_sedan_car":-.313,"black_suv":-.416,"black_crossover_suv":-.341,
 "blue_pickup_truck":-.394,"yellow_taxi_cab":-.358,
 "blue_sport_bike_motorcycle":-.647,"black_cruiser_motorcycle":-.536,
 "cafe_racer_motorcycle":-.602,"blue_motocross_bike":-.664,
 "city_transit_bus":-.357,"indian_state_transport_bus":-.671,
 "coach_tour_bus":-.335,"luxury_sleeper_bus":-.371
}

static func get_spec(key:String)->Dictionary:
	for v:Dictionary in FLEET:
		if v["key"]==key:
			return v.duplicate(true)
	push_error("Approved vehicle key missing: "+key)
	return FLEET[0].duplicate(true)

static func all_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for item:Dictionary in FLEET:
		result.append(item.duplicate(true))
	return result

static func model_path(key:String)->String:
	if key=="green_sedan":return HighDetail.GREEN
	if key=="black_sedan":return HighDetail.BLACK
	return "res://assets/vehicle_fleet/"+key+"_wheels.glb"

static func paint_path(key:String,shade:String)->String:
	return "res://assets/vehicle_paints/"+key+"_"+shade+".jpg"

static func paint_next(shade:String)->String:
	var i:int=COLOR_KEYS.find(shade)
	return COLOR_KEYS[(i+1)%COLOR_KEYS.size()]

static func color_description(shade:String)->String:
	return str(COLOR_NAMES.get(shade,"Original"))
