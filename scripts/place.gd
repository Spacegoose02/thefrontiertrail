class_name Place
extends RefCounted
## The settings that make one stretch of land differ from another.

var id := ""
var title := ""
var land_seed := 1849
## Size and frequency of the two sine waves that bend the road.
var road_waves := Vector4(13.0, 0.017, 5.0, 0.043)
## Above 1 the road is wider, for a town street.
var road_spread := 1.0
## Below 1 the hills are gentler.
var hills := 1.0
## Where the open ground ends, measured from the middle.
var forest_start := 118.0
var has_fence := false
## Distance from the road to the middle of a river beside it. 0 means no river.
var river_offset := 0.0
var river_width := 18.0
var river_level := -2.5
## How high the ridge across the river climbs.
var gorge := 0.0
## How high the ridge on the other side of the road climbs. 0 means none.
var near_ridge := 0.0
## How far from the road that ridge begins.
var ridge_start := 34.0
## How steeply the road climbs away from the start, in meters for each meter.
var climb := 0.0
## How steeply the hillside rises on the right of the road and falls on the left.
var side_slope := 0.0
## A patch of bare earth: x, z and radius.
var bare := Vector3.ZERO
## How high the sun stands, in degrees. A deep valley needs it higher.
var sun_height := 27.0
## Where the player starts, as a distance along the road.
var start_z := 62.0


static func named(which: String, journey_seed: int) -> Place:
	var place := Place.new()
	place.id = which
	match which:
		"salem":
			place.title = "Salem, Virginia"
			place.land_seed = 1802
			place.road_waves = Vector4(5.0, 0.012, 1.0, 0.04)
			place.road_spread = 2.1
			place.hills = 0.22
			place.forest_start = 145.0
			place.start_z = 72.0
		"clifton_forge":
			place.title = "Clifton Forge, on the Jackson River"
			place.land_seed = 1846
			place.road_waves = Vector4(24.0, 0.0125, 3.0, 0.04)
			place.hills = 0.6
			place.forest_start = 82.0
			place.river_offset = 36.0
			place.gorge = 105.0
			place.sun_height = 46.0
			place.near_ridge = 90.0
			place.bare = Vector3(-6.0, -14.0, 28.0)
			place.start_z = 84.0
		"alleghany":
			place.title = "Alleghany Mountain"
			place.land_seed = journey_seed + 7
			place.road_waves = Vector4(20.0, 0.021, 4.0, 0.05)
			place.hills = 0.35
			# Below 0, so that the woods reach the road everywhere.
			place.forest_start = -30.0
			place.climb = 0.12
			place.side_slope = 0.5
			place.start_z = 128.0
		_:
			place.id = "great_road"
			place.title = "The Great Road, west of Salem"
			place.land_seed = journey_seed
			place.has_fence = true
	return place
