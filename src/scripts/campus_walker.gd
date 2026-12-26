extends CharacterBody3D
## Pedestrian explorer. Uses the existing campus surface collision and navmesh.
signal route_status(message: String)

const WALK_SPEED := 7.5
const TURN_SPEED := 2.1
const ARRIVAL_DISTANCE := 1.5
const STUCK_TIMEOUT := 3.0
var camera: Camera3D
var active := false
var route := PackedVector3Array()
var waypoint := 0
var destination_name := ""
var stuck_time := 0.0
var last_position := Vector3.ZERO

func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	camera = Camera3D.new()
	camera.name = "WalkingCamera"
	camera.position.y = 1.65
	camera.far = 1200.0
	add_child(camera)
	collision_layer = 0
	collision_mask = 3
	floor_snap_length = 0.4
	set_physics_process(false)

func set_active(value: bool) -> void:
	active = value
	velocity = Vector3.ZERO
	if not active:
		cancel_route()
		set_physics_process(false)
	else:
		camera.make_current()
		set_physics_process(true)

func begin_route(points: PackedVector3Array, landmark: String) -> bool:
	cancel_route()
	if points.size() < 2:
		route_status.emit("No traversable route found. Explore on foot instead.")
		return false
	route = points.duplicate()
	waypoint = 1
	destination_name = landmark
	stuck_time = 0.0
	last_position = global_position
	route_status.emit("Walking towards %s. Use movement controls to stop." % landmark)
	return true

func cancel_route() -> void:
	route.clear()
	waypoint = 0
	stuck_time = 0.0
	destination_name = ""

func _physics_process(delta: float) -> void:
	if not active:
		return
	var forward := Input.get_action_strength("front") + Input.get_action_strength("ui_up") - Input.get_action_strength("back") - Input.get_action_strength("ui_down")
	var turn := Input.get_action_strength("left") + Input.get_action_strength("ui_left") - Input.get_action_strength("right") - Input.get_action_strength("ui_right")
	if absf(forward) > 0.1 or absf(turn) > 0.1:
		if not route.is_empty():
			cancel_route()
			route_status.emit("Manual walking. Choose a landmark to start another route.")
		rotation.y += clampf(turn, -1.0, 1.0) * TURN_SPEED * delta
	var motion := -global_transform.basis.z * clampf(forward, -1.0, 1.0) * WALK_SPEED
	if not route.is_empty():
		while waypoint < route.size():
			var offset := route[waypoint] - global_position
			offset.y = 0.0
			if offset.length() > ARRIVAL_DISTANCE:
				motion = offset.normalized() * WALK_SPEED
				rotation.y = lerp_angle(rotation.y, atan2(-motion.x, -motion.z), minf(1.0, delta * 7.0))
				break
			waypoint += 1
		if waypoint >= route.size():
			var name_at_arrival := destination_name
			cancel_route()
			motion = Vector3.ZERO
			route_status.emit("Arrived near %s." % name_at_arrival)
	velocity.x = motion.x
	velocity.z = motion.z
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if not route.is_empty():
		if global_position.distance_squared_to(last_position) < 0.0004:
			stuck_time += delta
			if stuck_time > STUCK_TIMEOUT:
				cancel_route()
				route_status.emit("Route blocked. Continue manually or choose another landmark.")
		else:
			stuck_time = 0.0
		last_position = global_position
