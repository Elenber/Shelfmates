extends RefCounted

const SPOTS := [140, 181, 222, 263, 310, 360, 410, 460]
const START := [3, 6, 1]
const HOP := 0.48

var ids: Array[String] = []
var spots: Array[int] = []
var facing: Array[int] = []
var art: Array[Rect2] = []
var boxes: Array[Rect2] = []
var dirty := true
var caption := ""
var caption_end := 0.0
var next_action := 4.0
var strolling := -1
var destination := 0
var started := 0.0
var duration := 1.4
var jumping := -1
var hop_start := 0.0

func sync(chosen: Array[String]) -> void:
	if ids == chosen:
		return
	ids = chosen
	spots.clear()
	facing.clear()
	art.resize(ids.size())
	boxes.resize(ids.size())
	strolling = -1
	jumping = -1
	caption = ""
	for i in ids.size():
		spots.append(START[i])
		facing.append(-1 if i == 1 else 1)
		_pose(i, 0.0)
	dirty = true

func click(i: int, now: float) -> void:
	jumping = i
	hop_start = now
	caption = ids[i]
	caption_end = now + 1.5
	next_action = now + 4.0

func stroll(i: int, step: int, now: float, seconds: float) -> void:
	var target := spots[i] + step
	if target < 0 or target >= SPOTS.size() or target in spots:
		jumping = i
		hop_start = now
		return
	strolling = i
	destination = target
	facing[i] = step
	started = now
	duration = seconds

func advance(now: float, rng: RandomNumberGenerator, demo: bool) -> bool:
	if ids.is_empty():
		return false
	if not demo and now >= next_action and strolling < 0 and jumping < 0:
		next_action = now + rng.randf_range(3.0, 6.0)
		var i := rng.randi_range(0, ids.size() - 1)
		var step := 1 if rng.randf() < 0.5 else -1
		var target := spots[i] + step
		if target < 0 or target >= SPOTS.size() or target in spots:
			step = -step
		stroll(i, 0 if rng.randf() < 0.25 else step, now, rng.randf_range(1.0, 2.0))
	var changed := false
	if caption != "" and now >= caption_end:
		caption = ""
		changed = true
	if strolling >= 0 or jumping >= 0:
		for i in ids.size():
			_pose(i, now)
		if strolling >= 0 and now >= started + duration:
			spots[strolling] = destination
			strolling = -1
		if now >= hop_start + HOP:
			jumping = -1
		changed = true
	return changed

func _pose(i: int, now: float) -> void:
	var x := float(SPOTS[spots[i]])
	var feet := 62.0 if x < 290 else 32.0
	if i == strolling:
		var t := clampf((now - started) / duration, 0.0, 1.0)
		x = lerpf(x, SPOTS[destination], smoothstep(0.0, 1.0, t))
		if mini(spots[i], destination) == 3:
			# Rise before reaching the shelf edge, then settle on the ledge.
			var up := t if facing[i] > 0 else 1.0 - t
			feet -= 30.0 * smoothstep(0.0, 0.42, up) + 5.0 * sin(PI * up)
		else:
			feet -= 2.5 * absf(sin(PI * 4.0 * t))
	if i == jumping:
		var air := clampf((now - hop_start) / HOP, 0.0, 1.0)
		feet -= minf(11.0, feet - 25.0) * 4.0 * air * (1.0 - air)
	# A little squash keeps the entire hop inside the 32 px upper strip.
	var height := minf(feet, 30.0)
	art[i] = Rect2(x - 15, feet - height, 30, height)
	var box := capture_box(art[i])
	if boxes[i] != box:
		boxes[i] = box
		dirty = true

static func capture_box(rect: Rect2) -> Rect2:
	var left := snappedf(rect.get_center().x, 4.0) - 18
	var top := floorf(rect.position.y / 4.0) * 4
	return Rect2(left, top, 36, 62 - top)

## Trace the highest occupied interval at each x. Shared edges disappear,
## even for touching boxes at the machine or the step between floors.
static func outline(bounds: Array[Rect2]) -> PackedVector2Array:
	var edges := [120.0, 290.0, 480.0]
	for box in bounds:
		edges.append(clampf(box.position.x, 120, 480))
		edges.append(clampf(box.end.x, 120, 480))
	edges.sort()
	var points := PackedVector2Array([Vector2.ZERO])
	var y := 0.0
	for x in edges:
		if x == 480:
			break
		var top := 60.0 if x < 290 else 30.0
		for box in bounds:
			if x >= box.position.x and x < box.end.x:
				top = minf(top, box.position.y)
		if top != y:
			points.append(Vector2(x, y))
			points.append(Vector2(x, top))
			y = top
	points.append(Vector2(480, y))
	points.append(Vector2(480, 160))
	points.append(Vector2(0, 160))
	return points
