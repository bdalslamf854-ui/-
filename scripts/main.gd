extends Node3D

# A self-contained, asset-free Godot 4 driving prototype.
const ROAD_LENGTH := 1000.0
const MAX_FORWARD_SPEED := 42.0
const MAX_REVERSE_SPEED := 12.0

var car: CharacterBody3D
var camera: Camera3D
var speed_label: Label
var gear_label: Label
var wheel_pivots: Array[Node3D] = []
var touch_actions := {}
var steering_value := 0.0

func _ready() -> void:
	_setup_input()
	_build_world()
	_build_car()
	_build_camera()
	_build_hud()

func _physics_process(delta: float) -> void:
	if car == null:
		return
	_drive(delta)
	_update_wheels(delta)
	_update_hud()

func _process(delta: float) -> void:
	if camera != null and car != null:
		var target := car.global_position + Vector3(0.0, 4.2, 10.5)
		camera.global_position = camera.global_position.lerp(target, min(delta * 4.0, 1.0))
		camera.look_at(car.global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP)

func _setup_input() -> void:
	_add_key_action("accelerate", [KEY_W, KEY_UP])
	_add_key_action("reverse", [KEY_S, KEY_DOWN])
	_add_key_action("steer_left", [KEY_A, KEY_LEFT])
	_add_key_action("steer_right", [KEY_D, KEY_RIGHT])
	_add_key_action("handbrake", [KEY_SPACE])

func _add_key_action(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		InputMap.action_add_event(action_name, event)

func _build_world() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	add_child(environment_node)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_energy = 1.15
	sunlight.shadow_enabled = true
	add_child(sunlight)

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(1000.0, 0.5, ROAD_LENGTH)
	ground_shape.shape = ground_box
	ground_shape.position = Vector3(0.0, -0.25, 0.0)
	ground.add_child(ground_shape)
	_make_box(ground, "Grass", Vector3(1000.0, 0.5, ROAD_LENGTH), Vector3(0.0, -0.25, 0.0), Color(0.20, 0.34, 0.17))

	_make_box(self, "Asphalt", Vector3(16.0, 0.08, ROAD_LENGTH), Vector3(0.0, 0.015, 0.0), Color(0.12, 0.13, 0.15))
	_make_box(self, "Center line", Vector3(0.16, 0.025, ROAD_LENGTH), Vector3(0.0, 0.07, 0.0), Color(0.95, 0.83, 0.35))
	for side in [-1.0, 1.0]:
		_make_box(self, "Road edge", Vector3(0.12, 0.03, ROAD_LENGTH), Vector3(side * 7.35, 0.075, 0.0), Color(0.92, 0.92, 0.88))
		for index in range(25):
			var z := -460.0 + float(index) * 38.0
			_make_box(self, "Lane dash", Vector3(0.12, 0.025, 12.0), Vector3(side * 3.7, 0.075, z), Color(0.87, 0.87, 0.82))

	_build_scenery()

func _build_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 92341
	for index in range(36):
		var z := -460.0 + float(index) * 27.0
		for side in [-1.0, 1.0]:
			var x := side * rng.randf_range(14.0, 23.0)
			var height := rng.randf_range(5.0, 16.0)
			var width := rng.randf_range(4.0, 8.0)
			var building_color := Color(rng.randf_range(0.30, 0.58), rng.randf_range(0.32, 0.57), rng.randf_range(0.35, 0.62))
			_make_box(self, "Roadside building", Vector3(width, height, rng.randf_range(7.0, 13.0)), Vector3(x, height * 0.5 - 0.05, z), building_color)
			var tree_x := side * rng.randf_range(10.0, 13.0)
			_make_box(self, "Tree trunk", Vector3(0.45, 2.2, 0.45), Vector3(tree_x, 1.1, z + 8.0), Color(0.28, 0.17, 0.09))
			_make_box(self, "Tree crown", Vector3(2.4, 3.0, 2.4), Vector3(tree_x, 3.2, z + 8.0), Color(0.12, 0.34, 0.15))

func _build_car() -> void:
	car = CharacterBody3D.new()
	car.name = "PlayerCar"
	car.position = Vector3(0.0, 0.75, 0.0)
	car.floor_snap_length = 0.3
	add_child(car)

	var collision := CollisionShape3D.new()
	var body_shape := BoxShape3D.new()
	body_shape.size = Vector3(1.9, 1.1, 4.0)
	collision.shape = body_shape
	car.add_child(collision)

	_make_box(car, "Lower body", Vector3(1.9, 0.55, 4.0), Vector3(0.0, 0.0, 0.0), Color(0.72, 0.08, 0.045))
	_make_box(car, "Cabin", Vector3(1.48, 0.7, 1.9), Vector3(0.0, 0.58, 0.15), Color(0.12, 0.20, 0.25))
	_make_box(car, "Hood", Vector3(1.72, 0.18, 1.05), Vector3(0.0, 0.3, -1.32), Color(0.82, 0.10, 0.055))
	_make_box(car, "Front bumper", Vector3(1.9, 0.2, 0.18), Vector3(0.0, -0.13, -2.02), Color(0.08, 0.08, 0.09))
	for side in [-1.0, 1.0]:
		_make_box(car, "Headlight", Vector3(0.38, 0.16, 0.06), Vector3(side * 0.62, 0.03, -2.04), Color(1.0, 0.91, 0.66))
		_make_box(car, "Tail light", Vector3(0.4, 0.16, 0.06), Vector3(side * 0.62, 0.03, 2.04), Color(0.8, 0.025, 0.02))
		for axle_z in [-1.3, 1.35]:
			var wheel_pivot := Node3D.new()
			wheel_pivot.position = Vector3(side * 0.98, -0.34, axle_z)
			car.add_child(wheel_pivot)
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.34
			wheel_mesh.bottom_radius = 0.34
			wheel_mesh.height = 0.24
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90.0
			var tire_material := StandardMaterial3D.new()
			tire_material.albedo_color = Color(0.035, 0.04, 0.045)
			tire_material.roughness = 0.95
			wheel.material_override = tire_material
			wheel_pivot.add_child(wheel)
			wheel_pivots.append(wheel_pivot)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.fov = 72.0
	camera.position = Vector3(0.0, 5.0, 12.0)
	add_child(camera)
	camera.current = true

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.025, 0.03, 0.72)
	panel.position = Vector2(18.0, 18.0)
	panel.size = Vector2(230.0, 82.0)
	layer.add_child(panel)

	speed_label = Label.new()
	speed_label.position = Vector2(32.0, 21.0)
	speed_label.add_theme_font_size_override("font_size", 26)
	layer.add_child(speed_label)
	gear_label = Label.new()
	gear_label.position = Vector2(34.0, 54.0)
	gear_label.add_theme_font_size_override("font_size", 16)
	gear_label.text = "WASD / الأسهم — قيادة"
	layer.add_child(gear_label)

	_add_control_button(layer, "◀", "steer_left", Control.PRESET_BOTTOM_LEFT, Vector2(24.0, -112.0), Vector2(82.0, 82.0))
	_add_control_button(layer, "▶", "steer_right", Control.PRESET_BOTTOM_LEFT, Vector2(116.0, -112.0), Vector2(82.0, 82.0))
	_add_control_button(layer, "فرامل", "reverse", Control.PRESET_BOTTOM_RIGHT, Vector2(-210.0, -112.0), Vector2(92.0, 82.0))
	_add_control_button(layer, "تسارع", "accelerate", Control.PRESET_BOTTOM_RIGHT, Vector2(-108.0, -112.0), Vector2(92.0, 82.0))

func _add_control_button(layer: CanvasLayer, caption: String, action: String, preset: Control.LayoutPreset, offset: Vector2, button_size: Vector2) -> void:
	var button := Button.new()
	button.text = caption
	button.set_anchors_preset(preset)
	button.position = offset
	button.size = button_size
	button.add_theme_font_size_override("font_size", 20)
	layer.add_child(button)
	button.button_down.connect(func(): _set_touch_action(action, true))
	button.button_up.connect(func(): _set_touch_action(action, false))
	button.tree_exiting.connect(func(): _set_touch_action(action, false))

func _set_touch_action(action: String, is_down: bool) -> void:
	touch_actions[action] = is_down

func _action_pressed(action: String) -> bool:
	return Input.is_action_pressed(action) or bool(touch_actions.get(action, false))

func _drive(delta: float) -> void:
	var throttle := float(_action_pressed("accelerate")) - float(_action_pressed("reverse"))
	var steer := float(_action_pressed("steer_right")) - float(_action_pressed("steer_left"))
	var horizontal_speed := Vector2(car.velocity.x, car.velocity.z).length()
	var forward := -car.global_transform.basis.z
	var signed_speed := car.velocity.dot(forward)

	if throttle > 0.0 and signed_speed < MAX_FORWARD_SPEED:
		car.velocity += forward * 17.0 * throttle * delta
	elif throttle < 0.0 and signed_speed > -MAX_REVERSE_SPEED:
		car.velocity += forward * 9.0 * throttle * delta

	if _action_pressed("reverse") and signed_speed > 0.5:
		car.velocity = car.velocity.move_toward(Vector3(0.0, car.velocity.y, 0.0), 24.0 * delta)
	elif throttle == 0.0:
		var drag := 2.3 if _action_pressed("handbrake") else 0.85
		var horizontal := Vector3(car.velocity.x, 0.0, car.velocity.z).move_toward(Vector3.ZERO, drag * delta)
		car.velocity.x = horizontal.x
		car.velocity.z = horizontal.z

	var grip := 3.2 if _action_pressed("handbrake") else 10.0
	var side_velocity := car.velocity - forward * car.velocity.dot(forward) - Vector3(0.0, car.velocity.y, 0.0)
	car.velocity -= side_velocity * min(grip * delta, 1.0)

	if horizontal_speed > 0.4:
		var direction_sign := 1.0 if signed_speed >= 0.0 else -1.0
		var steer_strength := clamp(horizontal_speed / 7.0, 0.15, 1.0)
		car.rotate_y(-steer * 1.45 * steer_strength * direction_sign * delta)

	if not car.is_on_floor():
		car.velocity.y -= 24.0 * delta
	else:
		car.velocity.y = -0.2
	car.move_and_slide()

func _update_wheels(delta: float) -> void:
	var speed := Vector2(car.velocity.x, car.velocity.z).length()
	for index in range(wheel_pivots.size()):
		var wheel_pivot := wheel_pivots[index]
		if index < 2:
			wheel_pivot.rotation.y = -steering_value * 0.35
		var wheel_mesh := wheel_pivot.get_child(0) as MeshInstance3D
		wheel_mesh.rotate_x(speed * delta * 0.9)
	steering_value = float(_action_pressed("steer_right")) - float(_action_pressed("steer_left"))
	for index in range(min(2, wheel_pivots.size())):
		wheel_pivots[index].rotation.y = -steering_value * 0.35

func _update_hud() -> void:
	var speed_kmh := int(round(Vector2(car.velocity.x, car.velocity.z).length() * 3.6))
	speed_label.text = "%03d km/h" % speed_kmh
	gear_label.text = "R  عكس" if _action_pressed("reverse") and car.velocity.dot(-car.global_transform.basis.z) < 0.0 else "D  قيادة  •  WASD / الأسهم"

func _make_box(parent: Node, node_name: String, box_size: Vector3, box_position: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	instance.mesh = mesh
	instance.position = box_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	instance.material_override = material
	parent.add_child(instance)
	return instance
