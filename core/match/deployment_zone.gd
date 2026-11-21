class_name DeploymentZone
extends RefCounted
## One deployment zone of a scenario: a named shape on the table plane (x, z
## in inches), given in data as a rectangle ("rect": [x0, z0, x1, z1]) or a
## polygon ("polygon": [[x, z], ...]).

const EPSILON: float = 0.0001

var name: String = ""
var polygon: PackedVector2Array = PackedVector2Array()


## The zone of a scenario's "zones" entry, or null with the reason in `errors`.
static func parse(data: Variant, source: String, errors: PackedStringArray) -> DeploymentZone:
	if not data is Dictionary:
		errors.append("%s: a zone must be an object with \"name\" and \"rect\" or \"polygon\"." % source)
		return null
	var zone: DeploymentZone = DeploymentZone.new()
	zone.name = String(data.get("name", ""))
	if data.has("rect"):
		var rect: Variant = data["rect"]
		if not rect is Array or (rect as Array).size() != 4:
			errors.append("%s: \"rect\" must be [x0, z0, x1, z1]." % source)
			return null
		var x0: float = minf(float(rect[0]), float(rect[2]))
		var x1: float = maxf(float(rect[0]), float(rect[2]))
		var z0: float = minf(float(rect[1]), float(rect[3]))
		var z1: float = maxf(float(rect[1]), float(rect[3]))
		if x1 - x0 <= 0.0 or z1 - z0 <= 0.0:
			errors.append("%s: \"rect\" has no area." % source)
			return null
		zone.polygon = PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])
	elif data.has("polygon"):
		var points: Variant = data["polygon"]
		if not points is Array or (points as Array).size() < 3:
			errors.append("%s: \"polygon\" needs at least three [x, z] points." % source)
			return null
		for point: Variant in points:
			if not point is Array or (point as Array).size() != 2:
				errors.append("%s: every polygon point must be [x, z]." % source)
				return null
			zone.polygon.append(Vector2(float(point[0]), float(point[1])))
	else:
		errors.append("%s: a zone needs \"rect\" or \"polygon\"." % source)
		return null
	if zone.name == "":
		errors.append("%s: a zone needs a \"name\"." % source)
		return null
	return zone


## Whether a base of `radius` centred at `p` lies wholly within the zone
## (touching its edge counts).
func contains_base(p: Vector2, radius: float) -> bool:
	if not contains_point(p):
		return false
	return _edge_distance(p) >= radius - EPSILON


## Whether point `p` is inside the zone (its edge included).
func contains_point(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, polygon) or _edge_distance(p) <= EPSILON


func _edge_distance(p: Vector2) -> float:
	var best: float = INF
	for i: int in polygon.size():
		var a: Vector2 = polygon[i]
		var b: Vector2 = polygon[(i + 1) % polygon.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best
