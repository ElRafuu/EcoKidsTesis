extends Area2D
signal collected

@export var auto_free_on_pick := true

@onready var anim: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var sprite: Sprite2D = get_node_or_null("SpriteTrash2D")

func _ready() -> void:
	monitoring = true
	play_appear()

func play_appear() -> void:
	if anim and anim.has_animation("appear"):
		anim.play("appear")
	else:
		# fallback: pequeño pop
		if sprite:
			sprite.scale = Vector2.ONE * 0.8
			var tw := create_tween()
			tw.tween_property(sprite, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func try_collect() -> bool:
	if _is_player_in_range():
		_collect()
		return true
	return false

func _is_player_in_range() -> bool:
	for a in get_overlapping_areas():
		if a.is_in_group("player_pickup") or a.name == "PickupArea":
			return true
	return false

func _collect() -> void:
	emit_signal("collected")
	if anim and anim.has_animation("pickup"):
		anim.play("pickup")
		if auto_free_on_pick:
			await anim.animation_finished
			queue_free()
	elif auto_free_on_pick:
		queue_free()
