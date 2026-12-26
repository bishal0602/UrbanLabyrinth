extends Node3D
## Orthographic map and pedestrian controls built from the existing scene landmarks.
## This is a schematic guide, not a surveyed or accessible pedestrian routing map.
const Walker = preload("res://scripts/campus_walker.gd")
const LANDMARKS := {
	"cit": "CIT",
	"White_house": "White House",
	"workshop": "Workshop",
	"Robotics": "Robotics",
	"material": "Materials building",
	"GuardHouse": "Guard house",
	"BctDepart": "Computer department",
	"ictc": "ICTC",
	"library": "Library",
}
const MAP_CENTER := Vector3(-65.0, 0.0, -125.0)
const MAP_SIZE := 320.0
var campus: Node3D
var car
var intro_camera: Camera3D
var legacy_ui: Control
var walker: Walker
var map_camera: Camera3D
var overlay: CanvasLayer
var pins: Control
var toolbar: VBoxContainer
var select_landmark: OptionButton
var status: Label
var movement_controls: HBoxContainer
var zoom_controls: HBoxContainer
var building_nodes: Array[Node3D] = []
var pin_buttons: Array[Button] = []
var mode_buttons: Dictionary = {}
var building_names: Array[String] = []
var mode := "intro"
var selected_index := -1
var map_focus := MAP_CENTER
var walked_once := false
var touch_actions: Array[String] = []
var route_mesh: MeshInstance3D
var panning_map := false

func configure(map_root: Node3D, vehicle: CharacterBody3D, tour: Camera3D, original_ui: Control) -> void:
	campus = map_root
	car = vehicle
	intro_camera = tour
	legacy_ui = original_ui

func _ready() -> void:
	walker = Walker.new()
	walker.name = "CampusWalker"
	add_child(walker)
	walker.route_status.connect(_on_walking_status)
	map_camera = Camera3D.new()
	map_camera.name = "CampusMapCamera"
	map_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_camera.size = MAP_SIZE
	map_camera.far = 1000.0
	add_child(map_camera)
	map_camera.rotation_degrees = Vector3(-90, 0, 0)
	_reset_map()
	route_mesh = MeshInstance3D.new()
	route_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(route_mesh)
	_collect_landmarks()
	_build_controls()
	show_map()

func _collect_landmarks() -> void:
	for id in LANDMARKS:
		var landmark := campus.get_node_or_null("Buildings/" + id) as Node3D
		if landmark != null:
			building_nodes.append(landmark)
			building_names.append(LANDMARKS[id])

func _build_controls() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 10
	add_child(overlay)
	pins = Control.new()
	pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(pins)
	pins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(building_nodes.size()):
		var pin := Button.new()
		pin.text = building_names[i]
		pin.add_theme_font_size_override("font_size", 14)
		pin.focus_mode = Control.FOCUS_NONE
		pin.toggle_mode = true
		pin.pressed.connect(_choose_landmark.bind(i))
		pins.add_child(pin)
		pin_buttons.append(pin)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.09, 0.12, 0.94)
	panel_style.border_color = Color(0.28, 0.43, 0.46)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 12
	panel_style.content_margin_right = 12
	panel_style.content_margin_top = 9
	panel_style.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(panel)
	toolbar = VBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 5)
	panel.add_child(toolbar)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 5)
	toolbar.add_child(row)
	_mode_button(row, "Map", "map", show_map)
	_mode_button(row, "Walk", "walk", show_walk)
	_mode_button(row, "Drive", "drive", show_drive)
	_mode_button(row, "Park", "parking", show_parking)
	_mode_button(row, "Tour", "intro", show_tour)
	select_landmark = OptionButton.new()
	select_landmark.add_item("Choose a landmark…")
	for landmark_name in building_names:
		select_landmark.add_item(landmark_name)
	select_landmark.item_selected.connect(_on_dropdown)
	row.add_child(select_landmark)
	_make_button(row, "Walk there", _walk_selected)
	zoom_controls = HBoxContainer.new()
	toolbar.add_child(zoom_controls)
	_make_button(zoom_controls, "−", _zoom.bind(1.22))
	_make_button(zoom_controls, "+", _zoom.bind(0.82))
	_make_button(zoom_controls, "Fit map", _reset_map)
	_make_button(zoom_controls, "Centre landmark", _center_selected)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toolbar.add_child(status)
	movement_controls = HBoxContainer.new()
	movement_controls.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(movement_controls)
	movement_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	movement_controls.offset_left = -125
	movement_controls.offset_right = 125
	movement_controls.offset_top = -64
	movement_controls.offset_bottom = -10
	_make_hold_button("Left", "ui_left")
	_make_hold_button("Fwd", "ui_up")
	_make_hold_button("Back", "ui_down")
	_make_hold_button("Right", "ui_right")

func _make_button(parent: Container, label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 40
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _mode_button(parent: Container, label: String, mode_name: String, callback: Callable) -> void:
	var button := _make_button(parent, label, callback)
	button.toggle_mode = true
	mode_buttons[mode_name] = button

func _make_hold_button(label: String, action: String) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(58, 48)
	button.focus_mode = Control.FOCUS_NONE
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	movement_controls.add_child(button)

func _press_action(action: String) -> void:
	if action not in touch_actions:
		touch_actions.append(action)
	Input.action_press(action)

func _release_action(action: String) -> void:
	touch_actions.erase(action)
	Input.action_release(action)

func _release_controls() -> void:
	for action in touch_actions.duplicate():
		_release_action(action)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_controls()

func _set_mode(next: String) -> void:
	_release_controls()
	mode = next
	for key in mode_buttons:
		mode_buttons[key].set_pressed_no_signal(key == next)
	panning_map = false
	legacy_ui.visible = next == "parking"
	pins.visible = next == "map"
	zoom_controls.visible = next == "map"
	movement_controls.visible = next == "walk" or next == "drive"
	if next != "map":
		route_mesh.mesh = null
	walker.set_active(next == "walk")
	car.set_drive_enabled(next == "drive" or next == "parking")
	if next != "drive" and next != "parking":
		car.cancel_autopilot()

func show_map() -> void:
	_set_mode("map")
	map_camera.make_current()
	status.text = "Campus overview · select a building, drag to pan, scroll to zoom. Map is schematic."
	_refresh_route_preview()

func show_tour() -> void:
	_set_mode("intro")
	intro_camera.make_current()
	status.text = "Campus flyover. Choose Map, Walk, or Drive to explore."

func show_drive() -> void:
	_set_mode("drive")
	car.cancel_autopilot()
	car.set_camera_current()
	Events.ui_set_drive.emit()
	status.text = "Drive with arrows or the on-screen controls. Shift boosts speed. Choose Park for automatic parking."

func show_parking() -> void:
	_set_mode("parking")
	car.set_camera_current()
	Events.ui_set_parking.emit()
	status.text = "Choose an existing parking location."

func show_walk() -> void:
	if not walked_once:
		var nav_map := get_world_3d().get_navigation_map()
		var near_car: Vector3 = car.global_position + Vector3(4.0, 0.0, 0.0)
		var start := NavigationServer3D.map_get_closest_point(nav_map, near_car)
		# If navigation hasn't synchronized, use the existing floor collider.
		if not NavigationServer3D.map_get_closest_point_owner(nav_map, near_car).is_valid():
			var query := PhysicsRayQueryParameters3D.create(near_car + Vector3.UP * 50.0, near_car - Vector3.UP * 100.0, 3, [car.get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			start = hit.get("position", near_car)
		walker.global_position = start + Vector3.UP * 0.2
		walked_once = true
	_set_mode("walk")
	status.text = "Walk with W/S and A/D (or arrows). Choose a landmark and Walk there for a route."

func place_map_camera() -> void:
	map_camera.global_position = map_focus + Vector3.UP * 350.0

func _zoom(factor: float) -> void:
	map_camera.size = clampf(map_camera.size * factor, 35.0, 850.0)

func _reset_map() -> void:
	map_focus = MAP_CENTER
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	map_camera.size = maxf(MAP_SIZE, 315.0 / maxf(aspect, 0.38))
	place_map_camera()

func _center_selected() -> void:
	if selected_index < 0:
		status.text = "Select a landmark to centre the map."
		return
	map_focus = building_nodes[selected_index].global_position
	place_map_camera()

func _on_dropdown(index: int) -> void:
	if index == 0:
		selected_index = -1
		for button in pin_buttons:
			button.set_pressed_no_signal(false)
		route_mesh.mesh = null
		status.text = "Choose a campus landmark."
	else:
		_choose_landmark(index - 1)

func _choose_landmark(index: int) -> void:
	if index < 0 or index >= building_nodes.size():
		return
	selected_index = index
	for i in range(pin_buttons.size()):
		pin_buttons[i].set_pressed_no_signal(i == index)
	select_landmark.select(index + 1)
	status.text = "%s selected. Walk there to approach the building via existing paths." % building_names[index]
	if mode == "map":
		_refresh_route_preview()

func _path_to_selected(from: Vector3) -> PackedVector3Array:
	if selected_index < 0:
		return PackedVector3Array()
	var nav_map := get_world_3d().get_navigation_map()
	var landmark_position := building_nodes[selected_index].global_position
	if not NavigationServer3D.map_get_closest_point_owner(nav_map, from).is_valid() or not NavigationServer3D.map_get_closest_point_owner(nav_map, landmark_position).is_valid():
		return PackedVector3Array()
	var start := NavigationServer3D.map_get_closest_point(nav_map, from)
	var goal := NavigationServer3D.map_get_closest_point(nav_map, landmark_position)
	if start.distance_to(from) > 50.0 or goal.distance_to(landmark_position) > 50.0:
		return PackedVector3Array()
	var path := NavigationServer3D.map_get_path(nav_map, start, goal, true)
	if path.is_empty() or path[-1].distance_to(goal) > 3.0:
		return PackedVector3Array()
	return path

func _refresh_route_preview() -> void:
	route_mesh.mesh = null
	if selected_index < 0:
		return
	var origin: Vector3 = walker.global_position if walked_once else car.global_position
	var points := _path_to_selected(origin)
	if points.size() < 2:
		return
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.65, 0.08)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, material)
	for point in points:
		mesh.surface_add_vertex(point + Vector3.UP * 0.65)
	mesh.surface_end()
	route_mesh.mesh = mesh

func _walk_selected() -> void:
	if selected_index < 0:
		status.text = "Choose a building first."
		return
	show_walk()
	var goal_name := building_names[selected_index]
	var path := _path_to_selected(walker.global_position)
	if path.size() == 1 and path[0].distance_to(walker.global_position) < 3.0:
		status.text = "Already near %s." % goal_name
		return
	walker.begin_route(path, goal_name)

func _on_walking_status(message: String) -> void:
	if mode == "walk":
		status.text = message

func _pan_map(screen_delta: Vector2) -> void:
	var units_per_pixel := map_camera.size / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	map_focus.x = clampf(map_focus.x - screen_delta.x * units_per_pixel, -280.0, 155.0)
	map_focus.z = clampf(map_focus.z - screen_delta.y * units_per_pixel, -330.0, 85.0)
	place_map_camera()

func _unhandled_input(event: InputEvent) -> void:
	if mode != "map":
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom(0.85)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom(1.18)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			panning_map = event.pressed
	elif event is InputEventMouseMotion and panning_map:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_pan_map(event.relative)
		else:
			panning_map = false
	elif event is InputEventScreenDrag:
		_pan_map(event.relative)

func _process(_delta: float) -> void:
	if mode != "map":
		return
	var rect := get_viewport().get_visible_rect()
	# Project labels from the real scene positions; suppress overlaps on small displays.
	var occupied: Array[Rect2] = []
	for index in range(building_nodes.size()):
		var button := pin_buttons[index]
		var point := map_camera.unproject_position(building_nodes[index].global_position)
		button.size = button.get_combined_minimum_size()
		var pos := point - button.size * 0.5
		var label_rect := Rect2(pos, button.size)
		var can_show := rect.grow(-6).encloses(label_rect) and pos.y > toolbar.get_global_rect().end.y + 24
		for used in occupied:
			if used.intersects(label_rect):
				can_show = false
				break
		button.visible = can_show
		if can_show:
			button.position = pos
			occupied.append(label_rect)
