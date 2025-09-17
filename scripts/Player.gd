extends CharacterBody2D
@export var speed: float = 220.0

var _juego: Node = null
@onready var anim_player: AnimationPlayer  = get_node_or_null("AnimationPlayer")
@onready var anim_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var sprite: Sprite2D              = get_node_or_null("SpritePlayer2D")

func _ready() -> void:
	_juego = get_tree().get_first_node_in_group("juego")
	_ensure_input_actions()
	_play_idle()

func _physics_process(_dt: float) -> void:
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir != Vector2.ZERO:
		dir = dir.normalized()
	velocity = dir * speed
	move_and_slide()

	if sprite and dir.x != 0.0:
		sprite.flip_h = dir.x < 0.0

	if dir == Vector2.ZERO:
		_play_idle()
	else:
		_play_move()

func _unhandled_input(e: InputEvent) -> void:
	var pressed_recoger := InputMap.has_action("recoger") and e.is_action_pressed("recoger")
	if e.is_action_pressed("ui_accept") or pressed_recoger:
		if _juego == null:
			_juego = get_tree().get_first_node_in_group("juego")
		if _juego and _juego.has_method("collect_nearby"):
			_juego.collect_nearby()

# ---- Anim helpers ----
func _play_idle() -> void:
	if anim_player:
		if anim_player.has_animation("idle"): anim_player.play("idle")
		elif anim_player.has_animation("Idle"): anim_player.play("Idle")
	elif anim_sprite:
		var names := anim_sprite.sprite_frames.get_animation_names()
		if "idle" in names: anim_sprite.play("idle")
		elif "Idle" in names: anim_sprite.play("Idle")

func _play_move() -> void:
	if anim_player:
		if anim_player.has_animation("walk"): anim_player.play("walk")
		elif anim_player.has_animation("run"): anim_player.play("run")
	elif anim_sprite:
		var names := anim_sprite.sprite_frames.get_animation_names()
		if "walk" in names: anim_sprite.play("walk")

# ---- Input helpers ----
func _ensure_input_actions() -> void:
	if not InputMap.has_action("recoger"):
		InputMap.add_action("recoger")
		var ev := InputEventKey.new()
		ev.physical_keycode = Key.KEY_SPACE    # <-- enum Key
		InputMap.action_add_event("recoger", ev)

	_ensure_wasd("ui_left",  Key.KEY_A)
	_ensure_wasd("ui_right", Key.KEY_D)
	_ensure_wasd("ui_up",    Key.KEY_W)
	_ensure_wasd("ui_down",  Key.KEY_S)

func _ensure_wasd(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action): return
	for ev in InputMap.action_get_events(action):
		var kev := ev as InputEventKey
		if kev and kev.physical_keycode == keycode:
			return
	var e := InputEventKey.new()
	e.physical_keycode = keycode
	InputMap.action_add_event(action, e)
