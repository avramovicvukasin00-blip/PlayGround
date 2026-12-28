extends CanvasLayer
class_name UIHUD
## Diegetic HUD, start/options/pause menus, mobile input and procedural analog texture/audio hooks.

var director: Node
var player: PlayerFPS
var root: Control
var menu_panel: PanelContainer
var hud_panel: PanelContainer
var objective_label: Label
var chapter_label: Label
var stats_label: Label
var message_label: Label
var boss_panel: PanelContainer
var boss_bar: ProgressBar
var touch_panel: Control
var overlay: ColorRect
var ambient_player: AudioStreamPlayer
var heartbeat_player: AudioStreamPlayer
var _options_panel: VBoxContainer
var _is_options := false

func _ready() -> void:
	layer = 8
	_build_ui()
	_build_audio_hooks()
	show_main_menu()

func bind(game_director: Node, fps_player: PlayerFPS) -> void:
	director = game_director
	player = fps_player
	player.stats_changed.connect(_on_stats_changed)
	player.callout_requested.connect(show_message)
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		_build_touch_controls()

func _build_ui() -> void:
	root = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	overlay = ColorRect.new()
	overlay.name = "VHS_CRT_Grain"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color(1, 1, 1, 0.025)
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nuniform float strength = 0.055;\nvoid fragment(){ vec2 uv=SCREEN_UV; float n=fract(sin(dot(floor(uv*vec2(1280.0,720.0))+TIME*19.0,vec2(12.9898,78.233)))*43758.5453); float scan=0.5+0.5*sin(uv.y*720.0*3.14159); COLOR=vec4(vec3(n*strength+scan*0.012),0.24); }"
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = shader
	overlay.material = shader_mat
	root.add_child(overlay)
	hud_panel = _panel(root, Vector2(24, 24), Vector2(364, 130))
	var hud_box: VBoxContainer = hud_panel.get_child(0)
	chapter_label = _label(hud_box, "CHAPTER 01 / WHITEOUT", 16, Color(0.74, 0.82, 0.82))
	objective_label = _label(hud_box, "Find your climbing gear.", 18, Color(0.93, 0.92, 0.84))
	stats_label = _label(hud_box, "VITALS 100  |  STAMINA 100", 15, Color(0.67, 0.77, 0.77))
	message_label = _label(root, "", 22, Color(0.92, 0.9, 0.81))
	message_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	message_label.position = Vector2(-350, -114)
	message_label.size = Vector2(700, 50)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel = _panel(root, Vector2(0, 32), Vector2(420, 58))
	boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	var boss_box: VBoxContainer = boss_panel.get_child(0)
	boss_box.add_theme_constant_override("separation", 2)
	var boss_title := _label(boss_box, "SIGNAL LOST", 13, Color(0.86, 0.75, 0.68))
	boss_title.name = "BossTitle"
	boss_bar = ProgressBar.new()
	boss_bar.min_value = 0
	boss_bar.max_value = 1
	boss_bar.value = 1
	boss_bar.show_percentage = false
	boss_box.add_child(boss_bar)
	boss_panel.visible = false
	_build_crosshair()
	_build_menu()

func _build_crosshair() -> void:
	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 21)
	cross.add_theme_color_override("font_color", Color(0.84, 0.89, 0.85, 0.72))
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-8, -15)
	root.add_child(cross)

func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.name = "Menu"
	menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	menu_panel.position = Vector2(-245, -265)
	menu_panel.size = Vector2(490, 530)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.04, 0.96)
	style.border_color = Color(0.39, 0.47, 0.46, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	menu_panel.add_theme_stylebox_override("panel", style)
	root.add_child(menu_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	menu_panel.add_child(box)
	var eyebrow := _label(box, "NORTHWIND EXPEDITION / CASE FILE 09", 12, Color(0.62, 0.7, 0.69))
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := _label(box, "RIDGE:\nARCHIVE 09", 35, Color(0.91, 0.92, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("line_spacing", -2)
	var subtitle := _label(box, "THE MOUNTAIN REMEMBERS", 13, Color(0.57, 0.67, 0.66))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var divider := HSeparator.new()
	box.add_child(divider)
	_button(box, "NEW EXPEDITION", func(): director.start_new_game())
	_button(box, "LOAD CHECKPOINT", func(): director.load_game(), not SaveManager.has_checkpoint)
	_button(box, "OPTIONS", _show_options)
	_button(box, "QUIT", func(): get_tree().quit())
	var foot := _label(box, "WASD MOVE  ·  MOUSE LOOK  ·  E INTERACT\nF ROPE  ·  LMB BAT  ·  RMB SIDEARM  ·  H MEDKIT", 11, Color(0.49, 0.59, 0.59))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.custom_minimum_size.y = 36
	_options_panel = VBoxContainer.new()
	_options_panel.add_theme_constant_override("separation", 14)
	_options_panel.visible = false
	box.add_child(_options_panel)
	_build_options()

func _build_options() -> void:
	_options_panel.add_child(_label(_options_panel, "FIELD SETTINGS", 21, Color(0.91, 0.92, 0.85)))
	_add_slider("MASTER VOLUME", "master_volume", 0.0, 1.0, 0.05)
	_add_slider("CAMERA SENSITIVITY", "sensitivity", 0.03, 0.4, 0.01)
	_add_slider("FIELD OF VIEW", "fov", 60.0, 100.0, 1.0)
	var fog := OptionButton.new()
	fog.add_item("FOG: LOW", 0)
	fog.add_item("FOG: STANDARD", 1)
	fog.add_item("FOG: DENSE", 2)
	fog.select(int(SaveManager.options.get("fog_quality", 1)))
	fog.item_selected.connect(func(index: int):
		SaveManager.set_option("fog_quality", index)
		if director:
			director.apply_fog_quality(index)
	)
	_options_panel.add_child(fog)
	_button(_options_panel, "BACK", _show_main_buttons)

func _add_slider(caption: String, key: String, minimum: float, maximum: float, step: float) -> void:
	var row := VBoxContainer.new()
	row.add_child(_label(row, caption, 12, Color(0.7, 0.77, 0.73)))
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = float(SaveManager.options.get(key, 0.5))
	slider.value_changed.connect(func(value: float):
		SaveManager.set_option(key, value)
		if key == "fov" and player:
			player.get_node("Head/Camera3D").fov = value
	)
	row.add_child(slider)
	_options_panel.add_child(row)

func _show_options() -> void:
	_is_options = true
	for child in menu_panel.get_child(0).get_children():
		if child is BaseButton:
			child.visible = false
	_options_panel.visible = true
	if director:
		director.set_game_paused(true)

func _show_main_buttons() -> void:
	_is_options = false
	_options_panel.visible = false
	for child in menu_panel.get_child(0).get_children():
		if child is BaseButton:
			child.visible = true

func _button(parent: Node, caption: String, callback: Callable, disabled := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.disabled = disabled
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color(0.88, 0.91, 0.85))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.91, 0.74))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _panel(parent: Node, at: Vector2, dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.position = at
	panel.size = dimensions
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.035, 0.04, 0.78)
	style.border_color = Color(0.25, 0.33, 0.33, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 13
	style.content_margin_right = 13
	style.content_margin_top = 9
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	return panel

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _build_touch_controls() -> void:
	touch_panel = Control.new()
	touch_panel.name = "TouchControls"
	touch_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(touch_panel)
	var stick := VirtualStick.new()
	stick.position = Vector2(32, -190)
	stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stick.size = Vector2(170, 170)
	stick.moved.connect(func(value: Vector2):
		if player:
			player.set_touch_move(value)
	)
	touch_panel.add_child(stick)
	var controls := [ ["HIT", "attack"], ["FIRE", "shoot"], ["JUMP", "jump"], ["ROPE", "rope"], ["HEAL", "heal"], ["USE", "interact"] ]
	for i in controls.size():
		var button := Button.new()
		button.text = controls[i][0]
		button.size = Vector2(68, 54)
		button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		button.position = Vector2(-80 - (i % 3) * 76, -90 - int(i / 3) * 64)
		var action: String = controls[i][1]
		button.button_down.connect(func():
			if player:
				player.do_touch_action(action)
		)
		touch_panel.add_child(button)

func set_chapter(chapter: int, title: String, objective: String) -> void:
	chapter_label.text = "CHAPTER %02d / %s" % [chapter, title.to_upper()]
	objective_label.text = objective

func set_objective(text: String) -> void:
	objective_label.text = text

func show_message(text: String, duration: float = 3.0) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(duration)
	tween.tween_property(message_label, "modulate:a", 0.0, 0.7)

func set_boss(name: String, health: float, maximum: float) -> void:
	boss_panel.visible = true
	boss_panel.get_node("VBoxContainer/BossTitle").text = name.to_upper()
	boss_bar.max_value = maximum
	boss_bar.value = maxf(0.0, health)

func hide_boss() -> void:
	boss_panel.visible = false

func _on_stats_changed(health: float, stamina: float, ammo: int, medkits: int) -> void:
	stats_label.text = "VITALS %03d  |  STAMINA %03d  |  %02d ROUNDS  |  %d MED" % [int(health), int(stamina), ammo, medkits]
	if heartbeat_player:
		if health <= 25.0 and not heartbeat_player.playing:
			heartbeat_player.play()
		elif health > 25.0 and heartbeat_player.playing:
			heartbeat_player.stop()

func show_main_menu() -> void:
	menu_panel.visible = true
	_show_main_buttons()
	for child in menu_panel.get_child(0).get_children():
		if child.name == "EndingContent":
			child.queue_free()
	hud_panel.visible = false
	boss_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_pause_menu() -> void:
	menu_panel.visible = true
	hud_panel.visible = true
	_show_main_buttons()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func hide_menu() -> void:
	menu_panel.visible = false
	hud_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_ending(title: String, body: String, good: bool) -> void:
	menu_panel.visible = true
	hud_panel.visible = false
	boss_panel.visible = false
	for child in menu_panel.get_child(0).get_children():
		child.visible = false
	var ending_box := VBoxContainer.new()
	ending_box.name = "EndingContent"
	ending_box.add_theme_constant_override("separation", 18)
	menu_panel.get_child(0).add_child(ending_box)
	var title_label := _label(ending_box, title, 30, Color(0.9, 0.91, 0.82))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var desc := _label(ending_box, body, 17, Color(0.72, 0.78, 0.73))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.y = 120
	_button(ending_box, "RETURN TO TITLE", func():
		ending_box.queue_free()
		director.return_to_title()
	)
	_button(ending_box, "QUIT", func(): get_tree().quit())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _build_audio_hooks() -> void:
	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "BlizzardAmbience"
	ambient_player.volume_db = -27.0
	ambient_player.stream = _noise_loop(22050, 2.0, 0.10)
	add_child(ambient_player)
	ambient_player.play()
	heartbeat_player = AudioStreamPlayer.new()
	heartbeat_player.name = "LowHPHeartbeat"
	heartbeat_player.volume_db = -11.0
	heartbeat_player.stream = _heartbeat_loop(22050, 1.2)
	add_child(heartbeat_player)

func _noise_loop(rate: int, seconds: float, intensity: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var count := int(rate * seconds)
	stream.loop_end = count
	var bytes := PackedByteArray()
	bytes.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var slow := sin(float(i) / rate * TAU * 36.0) * 2.0
		bytes[i] = clampi(128 + int(rng.randf_range(-1.0, 1.0) * 15.0 * intensity + slow * intensity), 0, 255)
	stream.data = bytes
	return stream

func _heartbeat_loop(rate: int, seconds: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var count := int(rate * seconds)
	stream.loop_end = count
	var bytes := PackedByteArray()
	bytes.resize(count)
	for i in count:
		var t := fposmod(float(i) / rate, seconds)
		var first := exp(-pow((t - 0.12) / 0.045, 2.0))
		var second := 0.62 * exp(-pow((t - 0.31) / 0.06, 2.0))
		var pulse := sin(t * TAU * 58.0) * (first + second) * 36.0
		bytes[i] = clampi(128 + int(pulse), 0, 255)
	stream.data = bytes
	return stream

class VirtualStick extends Control:
	signal moved(value: Vector2)
	var finger := -1
	var origin := Vector2.ZERO
	var offset := Vector2.ZERO
	var radius := 66.0
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and finger < 0:
				finger = event.index
				origin = event.position
				accept_event()
			elif not event.pressed and event.index == finger:
				finger = -1
				offset = Vector2.ZERO
				moved.emit(Vector2.ZERO)
				queue_redraw()
		elif event is InputEventScreenDrag and event.index == finger:
				offset = (event.position - origin).limit_length(radius)
				moved.emit(Vector2(offset.x / radius, offset.y / radius))
				queue_redraw()
	func _draw() -> void:
		draw_circle(size * 0.5, radius, Color(0.2, 0.25, 0.25, 0.35))
		draw_arc(size * 0.5, radius, 0, TAU, 48, Color(0.75, 0.8, 0.76, 0.45), 2.0)
		draw_circle(size * 0.5 + offset, 27.0, Color(0.72, 0.78, 0.71, 0.5))

# Wire-up: CanvasLayer with this script in the main scene. Call bind(GameDirector, PlayerFPS); it creates HUD/menu, CRT grain shader, audio hooks and touch controls. Expects the scene-wide game_director and player groups.
