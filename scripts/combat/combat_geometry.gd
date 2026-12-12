class_name CombatGeometry
extends RefCounted
## Flat (XZ) shapes shared by previews, telegraphs, hit tests and the AI.
## Every length here is in world units; convert card units once with cu().

const KIND_CIRCLE := &"circle"
const KIND_CONE := &"cone"
const KIND_RECT := &"rect"


static func cu(card_units: float) -> float:
	return CardSpatial3D.card_distance_to_world(card_units)


static func flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func flat_direction(from: Vector3, to: Vector3, fallback: Vector3 = Vector3.FORWARD) -> Vector3:
	var offset := flat(to - from)
	return offset.normalized() if offset.length() > 0.001 else fallback


static func rotate_flat(direction: Vector3, degrees: float) -> Vector3:
	return direction.rotated(Vector3.UP, deg_to_rad(degrees))


static func circle(center: Vector3, radius: float) -> Dictionary:
	return {"kind": KIND_CIRCLE, "center": center, "radius": radius}


## Sector from origin along dir. inner > 0 cuts the near part away (ring sector).
static func cone(origin: Vector3, dir: Vector3, radius: float, angle_degrees: float, inner: float = 0.0) -> Dictionary:
	return {
		"kind": KIND_CONE, "origin": origin, "dir": flat(dir).normalized(),
		"radius": radius, "angle": angle_degrees, "inner": inner,
	}


## Rectangle starting at origin and extending `length` along dir.
static func rect(origin: Vector3, dir: Vector3, length: float, width: float) -> Dictionary:
	return {
		"kind": KIND_RECT, "origin": origin, "dir": flat(dir).normalized(),
		"length": length, "width": width,
	}


## Rectangle centred on a point; `axis` is its long axis.
static func centered_rect(center: Vector3, axis: Vector3, length: float, width: float) -> Dictionary:
	var dir := flat(axis).normalized()
	return rect(center - dir * length * 0.5, dir, length, width)


## pad widens the shape (pass the unit radius for body hit tests, 0 for
## "is the unit's centre inside this zone" checks).
static func contains(shape: Dictionary, point: Vector3, pad: float = 0.0) -> bool:
	match shape.get("kind"):
		KIND_CIRCLE:
			return flat_distance(shape["center"], point) <= float(shape["radius"]) + pad
		KIND_CONE:
			var offset := flat(point - (shape["origin"] as Vector3))
			var distance := offset.length()
			if distance > float(shape["radius"]) + pad:
				return false
			if distance < float(shape["inner"]) - pad:
				return false
			if distance <= maxf(pad, 0.001):
				return true
			var half := deg_to_rad(float(shape["angle"]) * 0.5)
			var slack := asin(clampf(pad / distance, 0.0, 1.0))
			return absf((shape["dir"] as Vector3).angle_to(offset)) <= half + slack
		KIND_RECT:
			var local := local_coords(shape["origin"], shape["dir"], point)
			return (
				local.x >= -pad and local.x <= float(shape["length"]) + pad
				and absf(local.y) <= float(shape["width"]) * 0.5 + pad
			)
	return false


## x = distance along dir, y = signed lateral offset.
static func local_coords(origin: Vector3, dir: Vector3, point: Vector3) -> Vector2:
	var offset := flat(point - origin)
	var forward := flat(dir).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	return Vector2(offset.dot(forward), offset.dot(side))


## Distance along a->b (0..length) where it crosses segment c->d, or -1.
static func segment_cross_distance(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var p := Vector2(a.x, a.z)
	var r := Vector2(b.x - a.x, b.z - a.z)
	var q := Vector2(c.x, c.z)
	var s := Vector2(d.x - c.x, d.z - c.z)
	var denominator := r.cross(s)
	if absf(denominator) < 0.00001:
		return -1.0
	var t := (q - p).cross(s) / denominator
	var u := (q - p).cross(r) / denominator
	if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
		return -1.0
	return t * r.length()


static func point_segment_distance(point: Vector3, a: Vector3, b: Vector3) -> float:
	var p := Vector2(point.x, point.z)
	var start := Vector2(a.x, a.z)
	var segment := Vector2(b.x - a.x, b.z - a.z)
	var length_squared := segment.length_squared()
	if length_squared < 0.00001:
		return p.distance_to(start)
	var t := clampf((p - start).dot(segment) / length_squared, 0.0, 1.0)
	return p.distance_to(start + segment * t)


## Clamps `point` to at most `max_distance` from origin (flat).
static func clamp_point(origin: Vector3, point: Vector3, max_distance: float, min_distance: float = 0.0) -> Vector3:
	var offset := flat(point - origin)
	var distance := offset.length()
	if distance <= 0.001:
		return Vector3(origin.x, point.y, origin.z)
	var clamped := clampf(distance, min_distance, max_distance)
	var result := origin + offset / distance * clamped
	result.y = point.y
	return result
