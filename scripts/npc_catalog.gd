extends RefCounted
class_name NPCatalog
# The exact 15 models on Vamsi's approved Mint preview, in preview order.
const KEYS:Array[String]=[
	"a-pose-male-character",
	"realistic-female-character",
	"man-in-casual-clothes",
	"man-in-denim-jacket",
	"woman-in-casual-clothes",
	"construction-worker-character",
	"realistic-old-man",
	"elderly-black-man",
	"woman-with-ponytail",
	"realistic-plus-size-woman",
	"realistic-young-indian-woman",
	"man-in-varsity-jacket",
	"man-in-shorts",
	"female-athlete-character",
	"man-wearing-glasses"
]
const TITLES:Array[String]=[
	"City local","Casual woman","Everyday man","Denim local","Casual commuter",
	"Construction worker","Older resident","Retired resident","Young commuter",
	"Everyday woman","Young Indian woman","Varsity local","Beach local","Fitness local","City professional"
]
const BEACH:Array[int]=[12,13,0,2,8,10,1,4,11]
const AIRPORT:Array[int]=[14,4,0,3,1,11,8]
const PORT:Array[int]=[5,3,2,0,11,14,6]

static func path_for_index(index:int)->String:
	return "res://assets/npcs/"+KEYS[posmod(index,KEYS.size())]+".glb"

static func index_for_route(route_index:int,lane:int)->int:
	# Guarantee every approved style occurs in the first five routes, then
	# fit roles to the districts rather than spawning identical rows.
	if route_index<5:return route_index*3+lane
	if route_index>=20:return PORT[posmod(route_index*3+lane,PORT.size())]
	if route_index==19:return AIRPORT[posmod(route_index*3+lane,AIRPORT.size())]
	if route_index>=14:return BEACH[posmod(route_index*3+lane,BEACH.size())]
	return posmod(route_index*3+lane*7,KEYS.size())

# All 15 different approved models, matched to the actual per-vehicle
# handlebars, footrests, roof and chassis clearance by seated rig QA.
const DRIVER_FOR_FLEET:Array[int]=[3,14,1,9,4,5,12,13,0,2,11,7,10,8,6]

static func driver_path(index:int,_kind:String="car")->String:
	return path_for_index(DRIVER_FOR_FLEET[posmod(index,DRIVER_FOR_FLEET.size())])
