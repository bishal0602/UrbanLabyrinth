extends CharacterBody3D

@onready var navigation_agent: NavigationAgent3D
@onready var tires: Array[Node3D] = [$back_right, $back_left, $front_right, $front_left]
@onready var camera_3d: Camera3D = $Camera3D

var SPEED := 25.0
var slow_speed := 10.0
var push_force := 30.0
var rotation_speed := 1.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

const TARGET_DISTANCE := 1.5
const PATH_WAIT_SECONDS := 1.0
const STALL_SECONDS := 4.0
# The original ICTC parking marker is 3.1 units above the baked parking
# surface. Allow this height offset but reject far-away horizontal targets.
const MAX_TARGET_HEIGHT_OFFSET := 4.0
const MAX_TARGET_PLANAR_OFFSET := 2.0

var drive_enabled := true
var autopilot_active := false
var _requested_target := Vector3.ZERO
var _target_projected := false
var _path_wait_elapsed := 0.0
var _stall_elapsed := 0.0
var _last_motion_position := Vector3.ZERO

func _ready() -> void:
	navigation_agent = NavigationAgent3D.new()
	add_child(navigation_agent)
	navigation_agent.radius = 1.0
	navigation_agent.height = 0.8
	navigation_agent.path_desired_distance = 1.5
	navigation_agent.target_desired_distance = TARGET_DISTANCE
	navigation_agent.path_postprocessing = NavigationPathQueryParameters3D.PATH_POSTPROCESSING_EDGECENTERED
	navigation_agent.debug_enabled = false
	navigation_agent.debug_use_custom = true
	navigation_agent.debug_path_custom_color = Color.LIGHT_SEA_GREEN
	navigation_agent.debug_path_custom_point_size = 4

	Events.parking_location_selected.connect(_on_parking_location_selected)
	Events.parking_location_reached.connect(_on_parking_location_reached)

# Keep physics enabled so the car still settles onto the ground when the
# player switches to another mode, without accepting its movement input.
func set_drive_enabled(enabled: bool) -> void:
	drive_enabled = enabled
	if not enabled:
		cancel_autopilot()
		velocity.x = 0.0
		velocity.z = 0.0

func cancel_autopilot() -> void:
	autopilot_active = false
	_target_projected = false
	_path_wait_elapsed = 0.0
	_stall_elapsed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	if is_instance_valid(navigation_agent):
		navigation_agent.debug_enabled = false
		navigation_agent.target_position = global_position

func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("ui_down", "ui_up") if drive_enabled else 0.0
	var turn := Input.get_axis("ui_right", "ui_left") if drive_enabled else 0.0
	var has_manual_input := not is_zero_approx(throttle) or not is_zero_approx(turn)

	# The same physics tick must not apply both human and automated motion.
	if autopilot_active and has_manual_input:
		cancel_autopilot()
		Events.ui_set_drive.emit()

	if not drive_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
	elif autopilot_active:
		_update_autopilot(delta)
	else:
		_update_manual_drive(throttle, turn, delta)

	if not is_on_floor():
		velocity.y -= gravity * delta

	# A single slide (and gravity integration) per fixed simulation step.
	var previous_position := global_position
	move_and_slide()
	var travelled := (global_position - previous_position).dot(global_transform.basis.z.normalized())
	for tire in tires:
		tire.rotate_x(travelled / 0.5)
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is RigidBody3D:
			collision.get_collider().apply_central_impulse(-collision.get_normal() * push_force)

func _update_manual_drive(throttle: float, turn: float, delta: float) -> void:
	# Preserve the original controls: the arrow keys turn while moving.
	rotation.y += throttle * turn * rotation_speed * delta
	var speed := SPEED if Input.is_action_pressed("shift") else slow_speed
	var direction := Vector3(0.0, 0.0, throttle).rotated(Vector3.UP, rotation.y)
	var target_velocity := direction * speed
	var weight := 1.0 - pow(0.7, delta * 60.0)
	velocity.x = lerpf(velocity.x, target_velocity.x, weight)
	velocity.z = lerpf(velocity.z, target_velocity.z, weight)

func _on_parking_location_selected(position: Vector3) -> void:
	cancel_autopilot()
	if not drive_enabled:
		return
	_requested_target = position
	autopilot_active = true
	_last_motion_position = global_position
	navigation_agent.debug_enabled = true
	# Do not read the path here: NavigationAgent3D calculates its new
	# path on the physics step when get_next_path_position() is called.

func _update_autopilot(delta: float) -> void:
	if not _target_projected:
		var map := navigation_agent.get_navigation_map()
		if not NavigationServer3D.map_get_closest_point_owner(map, _requested_target).is_valid():
			_wait_for_path(delta)
			return
		var snapped := NavigationServer3D.map_get_closest_point(map, _requested_target)
		var offset := snapped - _requested_target
		if Vector2(offset.x, offset.z).length() > MAX_TARGET_PLANAR_OFFSET or absf(offset.y) > MAX_TARGET_HEIGHT_OFFSET:
			_fail_route("The selected parking location is outside the navigation mesh.")
			return
		# Navigate to the actual driving surface, not the height of a
		# hand-authored marker (e.g. the ICTC parking point).
		navigation_agent.target_position = snapped
		_target_projected = true
	var next_position := navigation_agent.get_next_path_position()
	var path := navigation_agent.get_current_navigation_path()
	if path.is_empty():
		# A region may not yet be synchronized in the first physics tick.
		_wait_for_path(delta)
		if autopilot_active:
			_target_projected = false
		return
	_path_wait_elapsed = 0.0

	# An unreachable target can return a partial route. Don't treat the
	# last point of that route as a successful parking destination.
	if not navigation_agent.is_target_reachable():
		_fail_route("The selected parking location is outside the reachable route.")
		return

	var final_position := navigation_agent.get_final_position()
	var remaining := final_position - global_position
	var horizontal_remaining := Vector2(remaining.x, remaining.z).length()
	if navigation_agent.is_target_reached() or (
			horizontal_remaining <= TARGET_DISTANCE and absf(remaining.y) <= TARGET_DISTANCE):
		cancel_autopilot()
		Events.parking_location_reached.emit()
		return
	if navigation_agent.is_navigation_finished():
		_fail_route("The route ended before reaching the selected parking location.")
		return

	var offset := next_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	# Reduce the speed at a close waypoint instead of overshooting it.
	var goal_velocity := Vector3.ZERO
	if not is_zero_approx(distance):
		goal_velocity = offset.normalized() * minf(SPEED, distance / maxf(delta, 0.001))
	velocity.x = goal_velocity.x
	velocity.z = goal_velocity.z
	if goal_velocity.length_squared() > 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), 1.0 - pow(0.92, delta * 60.0))

	# If an obstacle physically blocks the route, return control instead
	# of remaining indefinitely in autopilot. Track planar progress so
	# a falling car does not count as forward progress.
	var displacement := global_position - _last_motion_position
	if Vector2(displacement.x, displacement.z).length_squared() > 0.25:
		_last_motion_position = global_position
		_stall_elapsed = 0.0
	else:
		_stall_elapsed += delta
		if _stall_elapsed >= STALL_SECONDS:
			_fail_route("The car is blocked; switching back to manual driving.")

func _wait_for_path(delta: float) -> void:
	_path_wait_elapsed += delta
	velocity.x = 0.0
	velocity.z = 0.0
	if _path_wait_elapsed >= PATH_WAIT_SECONDS:
		_fail_route("No navigation path to the selected parking location.")

func _fail_route(reason: String) -> void:
	cancel_autopilot()
	push_warning(reason)
	Events.ui_set_drive.emit()

func _on_parking_location_reached() -> void:
	cancel_autopilot()

func set_camera_current() -> void:
	camera_3d.current = true

func reset_camera_current() -> void:
	camera_3d.current = false
