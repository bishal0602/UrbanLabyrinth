extends Node3D
## A small deterministic floor and navmesh exercise the actual explorer scripts
## and main entry-point wiring while avoiding unrelated art imports.
var failures := 0

func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		failures += 1
		push_error(label)

func _ready() -> void:
	var scene := Node3D.new()
	scene.set_script(load("res://scripts/main.gd"))
	var map_root := Node3D.new()
	map_root.name = "Map"
	scene.add_child(map_root)
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	map_root.add_child(buildings)
	for key in ["cit", "White_house", "workshop", "Robotics", "material", "GuardHouse", "BctDepart", "ictc", "library"]:
		var building := Node3D.new()
		building.name = key
		buildings.add_child(building)
		building.position = Vector3(buildings.get_child_count() * 3, 0, -10)
	var car = load("res://scenes/car.tscn").instantiate()
	car.name = "car"
	scene.add_child(car)
	var camera_path := Path3D.new()
	camera_path.name = "camera_path"
	var curve := Curve3D.new()
	curve.add_point(Vector3(0, 10, 0))
	curve.add_point(Vector3(0, 10, -20))
	camera_path.curve = curve
	scene.add_child(camera_path)
	var follower := PathFollow3D.new()
	follower.name = "PathFollow3D"
	camera_path.add_child(follower)
	var tour := Camera3D.new()
	tour.name = "panning_camera"
	follower.add_child(tour)
	var ui := Control.new()
	ui.name = "UIContainer"
	scene.add_child(ui)
	var audio_player := AudioStreamPlayer3D.new()
	audio_player.name = "audio_player"
	scene.add_child(audio_player)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0, -0.5, 0)
	scene.add_child(floor_body)
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([
		Vector3(-45, 0, -45), Vector3(-45, 0, 45), Vector3(45, 0, 45), Vector3(45, 0, -45)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = mesh
	scene.add_child(region)
	add_child(scene)
	await _frames(10)
	var explorer = scene.explorer
	check(explorer != null, "Main scene creates explorer")
	if explorer == null:
		get_tree().quit(1)
		return
	check(explorer.mode == "map" and explorer.map_camera.current and not car.drive_enabled,
		"Map opens with car input disabled")
	check(explorer.building_nodes.size() == 9, "Nine scene-derived landmarks")
	var map_size: float = explorer.map_camera.size
	explorer._zoom(0.82)
	check(explorer.map_camera.size < map_size, "Map zooms")
	explorer._reset_map()
	check(is_equal_approx(explorer.map_camera.size, map_size), "Fit map restores zoom")
	explorer._choose_landmark(4)
	check(explorer.select_landmark.selected == 5, "Map pin selects matching option")
	explorer._center_selected()
	check(explorer.map_focus.is_equal_approx(buildings.get_child(4).global_position), "Center landmark")
	explorer._walk_selected()
	await _frames(10)
	check(explorer.mode == "walk" and explorer.walker.camera.current, "Walking camera activates")
	check(not explorer.walker.route.is_empty(), "Landmark walk uses a real navmesh route")
	var walking_origin: Vector3 = explorer.walker.global_position
	await _frames(30)
	check(explorer.walker.global_position.distance_to(walking_origin) > 0.2, "Automatic walk advances")
	Input.action_press("ui_up")
	await _frames(2)
	Input.action_release("ui_up")
	check(explorer.walker.route.is_empty(), "Manual walking interrupts route")
	explorer.show_drive()
	check(car.drive_enabled and not explorer.walker.active, "Drive disables walker")
	explorer.show_parking()
	check(ui.visible, "Parking mode opens existing controls")
	explorer.show_map()
	check(not ui.visible and not car.drive_enabled, "Map closes parking controls")
	explorer.show_tour()
	check(tour.current, "Original flyover remains available")
	print("Campus explorer core regression: ", "PASS" if failures == 0 else "%d FAILURE(S)" % failures)
	get_tree().quit(0 if failures == 0 else 1)

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame
