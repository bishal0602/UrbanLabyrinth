extends Node
## Run: godot --headless --audio-driver Dummy --path src res://tests/test_campus_explorer.tscn
var failures: Array[String] = []

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		push_error(label)

func _ready() -> void:
	var campus = load("res://scenes/main.tscn").instantiate()
	add_child(campus)
	for i in range(45):
		await get_tree().physics_frame
	var explorer = campus.explorer
	check(explorer != null, "Explorer initialized")
	if explorer == null:
		get_tree().quit(1)
		return
	check(explorer.mode == "map", "Campus map is the entry point")
	check(explorer.building_nodes.size() == 9, "9 original scene landmarks")
	check(explorer.map_camera.current, "Orthographic camera current")
	var initial_size: float = explorer.map_camera.size
	explorer._zoom(0.82)
	check(explorer.map_camera.size < initial_size, "Zoom in")
	explorer._reset_map()
	check(is_equal_approx(explorer.map_camera.size, initial_size), "Fit map")
	var center: Vector3 = explorer.map_focus
	explorer._pan_map(Vector2(15, 10))
	check(explorer.map_focus != center, "Map can pan")
	explorer._choose_landmark(1)
	check(explorer.select_landmark.selected == 2, "Pin selects matching landmark")
	explorer._center_selected()
	check(explorer.map_focus.is_equal_approx(explorer.building_nodes[1].global_position), "Center follows selected building")
	explorer.show_walk()
	for i in range(30):
		await get_tree().physics_frame
	check(explorer.walker.active, "Pedestrian mode activates walker")
	check(explorer.walker.camera.current, "Walking camera current")
	var start: Vector3 = explorer.walker.global_position
	Input.action_press("ui_up")
	for i in range(20):
		await get_tree().physics_frame
	Input.action_release("ui_up")
	var moved: Vector3 = explorer.walker.global_position - start
	check(Vector2(moved.x, moved.z).length() > 0.1, "Walking movement")
	# Route to an existing real scene landmark, validating against the same navmesh.
	var reachable := 0
	for i in range(explorer.building_nodes.size()):
		explorer._choose_landmark(i)
		var path: PackedVector3Array = explorer._path_to_selected(explorer.walker.global_position)
		if path.size() >= 2:
			reachable += 1
	check(reachable == explorer.building_nodes.size(), "All nine landmarks have complete routes on the campus mesh")
	explorer.show_drive()
	check(explorer.mode == "drive" and not explorer.walker.active, "Drive mode stops walking")
	explorer.show_parking()
	check(explorer.legacy_ui.visible, "Original parking UI remains available")
	explorer.show_map()
	check(explorer.map_camera.current and not explorer.legacy_ui.visible, "Return to map closes legacy UI")
	explorer.show_tour()
	check(explorer.intro_camera.current, "Original flyover remains available")
	print("Campus explorer regression: %d reachable landmarks, %d failures" % [reachable, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)
