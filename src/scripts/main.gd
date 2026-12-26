extends Node3D

var camera_velocity = 30
@onready var camera_path = $camera_path
@onready var path_follow_3d = $camera_path/PathFollow3D
@onready var panning_camera = $camera_path/PathFollow3D/panning_camera
@onready var car = $car
@onready var audio_player = $audio_player

var audio_stream


var explorer

func _ready() -> void:
	explorer = preload("res://scripts/campus_explorer.gd").new()
	explorer.configure($Map, car, panning_camera, $UIContainer)
	add_child(explorer)
	Events.parking_location_selected.connect(_on_parking_picked)
	Events.parking_location_reached.connect(_on_parking_arrived)
	Events.ui_set_drive.connect(_on_drive_requested)

func _on_parking_picked(_position: Vector3) -> void:
	# Keep the original automatic parking journey visible after the menu closes.
	$UIContainer.visible = false

func _on_parking_arrived() -> void:
	if explorer.mode == "parking":
		explorer.show_drive()

func _on_drive_requested() -> void:
	if explorer.mode == "parking":
		explorer.show_drive()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("park"):
		explorer.show_parking()
	elif event.is_action_pressed("go_back"):
		explorer.show_drive()
	elif event.is_action_pressed("exit"):
		explorer.show_map()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_M: explorer.show_map()
			KEY_F: explorer.show_walk()

func _process(delta: float) -> void:
	if explorer.mode == "intro":
		path_follow_3d.progress += camera_velocity * delta

func _on_area_3d_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_1.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
	pass # Replace with function body.


func _on_music_2_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_2.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
		
	pass # Replace with function body.


func _change_stream(new_stream : AudioStream): 
	if(new_stream != audio_stream):
			if(audio_player.playing):
				audio_player.stop()
			audio_player.stream = new_stream
			audio_stream = new_stream
			audio_player.play()


func _on_music_3_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_3.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
	
	pass # Replace with function body.


func _on_music_4_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_4.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
	
	pass # Replace with function body.


func _on_music_5_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_5.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
	
	pass # Replace with function body.


func _on_music_6_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_6.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
	
	pass # Replace with function body.


func _on_music_7_body_entered(body):
	if not OS.has_feature("web") and body.is_in_group("player"):
		var  new_stream :AudioStream = load("res://Resources/music/track_7.mp3")
		if(new_stream != audio_stream):
			_change_stream(new_stream)
	
	pass # Replace with function body.
