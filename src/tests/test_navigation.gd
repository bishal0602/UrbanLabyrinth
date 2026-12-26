extends Node3D
## Run with Godot 4.2+: godot --headless --path src res://tests/test_navigation.tscn

var failures := 0
var arrival_count := 0
var manual_count := 0

func _ready() -> void:
	_test_boundary_planes()
	Events.parking_location_reached.connect(func(): arrival_count += 1)
	Events.ui_set_drive.connect(func(): manual_count += 1)

	# A tiny deterministic world uses the actual car scene and navigation
	# server, independent of the full campus and its larger assets.
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	floor_shape.shape.size = Vector3(100, 1, 100)
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)

	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([
		Vector3(-45, 0, -45), Vector3(-45, 0, 45),
		Vector3(45, 0, 45), Vector3(45, 0, -45)
	])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = mesh
	add_child(region)

	var car = load("res://scenes/car.tscn").instantiate()
	car.position = Vector3(0, 3, 0)
	add_child(car)
	car.set_drive_enabled(false)
	await _frames(60)
	_expect(car.is_on_floor(), "Disabled input leaves gravity working")
	car.set_drive_enabled(true)

	# Drive to a valid destination through the existing event entry point.
	# Match the original ICTC marker's measured 3.1-unit vertical offset.
	Events.parking_location_selected.emit(Vector3(8, 3.1, 8))
	_expect(car.autopilot_active, "Valid selection queues route")
	await _frames(100)
	_expect(arrival_count == 1 and not car.autopilot_active, "Successful route arrives exactly once")
	_expect(Vector2(car.position.x - 8, car.position.z - 8).length() <= 2.0, "Car reaches destination with existing campus marker height offset")

	# An already-near target must stop safely, without indexing a path
	# with fewer than two points.
	Events.parking_location_selected.emit(Vector3(car.position.x, 0, car.position.z))
	await _frames(10)
	_expect(arrival_count == 2 and not car.autopilot_active, "Short route completes safely")

	# A held arrow (also used by touch controls via Input.action_press)
	# interrupts automated movement; moving must continue under manual input.
	Events.parking_location_selected.emit(Vector3(-30, 0, -30))
	await _frames(2)
	_expect(car.autopilot_active, "Distant route is active")
	var before_override: Vector3 = car.position
	Input.action_press("ui_up")
	await _frames(18)
	Input.action_release("ui_up")
	_expect(not car.autopilot_active and arrival_count == 2 and manual_count == 1, "Manual input cancels autopilot once")
	_expect(Vector2(car.position.x - before_override.x, car.position.z - before_override.z).length() > 0.5, "Manual physics continues after override")

	# Retargeting a moving car only keeps the newest request.
	Events.parking_location_selected.emit(Vector3(-35, 0, 35))
	await _frames(2)
	Events.parking_location_selected.emit(Vector3(35, 0, -35))
	_expect(car.autopilot_active, "Retargeting replaces pending route")
	car.set_drive_enabled(false)
	var parked_position: Vector3 = car.position
	Input.action_press("ui_up")
	await _frames(12)
	Input.action_release("ui_up")
	_expect(not car.autopilot_active, "Switching mode cancels the active route")
	_expect(Vector2(car.position.x - parked_position.x, car.position.z - parked_position.z).length() < 0.05, "Inactive mode ignores drive input")
	car.set_drive_enabled(true)

	# A target far beyond the reachable mesh must not be a false success.
	Events.parking_location_selected.emit(Vector3(200, 0, 200))
	await _frames(80)
	_expect(not car.autopilot_active and arrival_count == 2 and manual_count == 2, "Unreachable target restores manual control, without fake arrival")

	# A separate valid navigation region is still unreachable if there is
	# no connection from the car's region. Partial paths are not success.
	var island := NavigationRegion3D.new()
	island.navigation_mesh = mesh
	island.position = Vector3(120, 0, 0)
	add_child(island)
	await _frames(4)
	Events.parking_location_selected.emit(Vector3(120, 0, 0))
	await _frames(80)
	_expect(not car.autopilot_active and arrival_count == 2 and manual_count == 3, "Disconnected navigation region does not count as arrival")

	# A movable physics obstacle may block a previously baked route.
	# Create a wall that has no effect on the existing navigation mesh.
	car.velocity = Vector3.ZERO
	car.position = Vector3(0, 3, 0)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	wall_shape.shape = BoxShape3D.new()
	wall_shape.shape.size = Vector3(1, 8, 40)
	wall.add_child(wall_shape)
	wall.position = Vector3(4, 4, 0)
	add_child(wall)
	await _frames(60)
	Events.parking_location_selected.emit(Vector3(15, 0, 0))
	await _frames(320)
	_expect(not car.autopilot_active and arrival_count == 2 and manual_count == 4, "Physics obstruction eventually restores manual control")

	var empty_map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_active(empty_map, true)
	car.navigation_agent.set_navigation_map(empty_map)
	await _frames(3)
	Events.parking_location_selected.emit(Vector3(20, 0, 20))
	await _frames(85)
	_expect(not car.autopilot_active and arrival_count == 2 and manual_count == 5, "Empty path times out safely")
	car.navigation_agent.set_navigation_map(region.get_navigation_map())
	await _frames(2)
	NavigationServer3D.free_rid(empty_map)

	print("Navigation regression: ", "PASS" if failures == 0 else "%d FAILURE(S)" % failures)
	get_tree().quit(1 if failures > 0 else 0)

func _test_boundary_planes() -> void:
	_expect(Algorithms.generate_boundary_planes(PackedVector3Array()).is_empty(), "Empty path returns no planes")
	_expect(Algorithms.generate_boundary_planes(PackedVector3Array([Vector3.ZERO])).is_empty(), "Single-point path returns no planes")
	_expect(Algorithms.generate_boundary_planes(PackedVector3Array([Vector3.ZERO, Vector3.ZERO])).is_empty(), "Coincident path returns no planes")
	var path := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3(0.1, 0, 0), Vector3(1, 0, 0)])
	var planes := Algorithms.generate_boundary_planes(path)
	_expect(planes.size() == 2, "Repeated vertices removed; one plane per segment")
	if planes.size() == 2:
		_expect(planes[0].point.x > 0.0 and planes[0].point.x < 0.1, "Turning point stays within short segment")
		_expect(planes[-1].point.is_equal_approx(path[-1]), "Final plane preserves destination")
		_expect(not planes[0].plane.normal.is_zero_approx(), "No zero-normal planes")
	_expect(Algorithms.find_path(Vector3.ZERO, Vector3.ONE).is_empty(), "Uninitialized A* returns empty path")

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func _expect(condition: bool, name: String) -> void:
	if condition:
		print("PASS: ", name)
	else:
		failures += 1
		push_error("FAIL: " + name)
