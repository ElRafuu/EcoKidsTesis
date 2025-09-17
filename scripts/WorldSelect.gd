# WorldSelect.gd — Godot 4.4.1
# Selector de mundos (4 tarjetas) con iconos opcionales, feedback de hover/foco y cambio de escena.

extends Control

# ------------------ Datos de mundos ------------------
# name: texto visible en la tarjeta
# texture: (opcional) icono/imagen para la tarjeta
# scene: escena destino (selector de niveles del mundo)
const WORLDS: Array[Dictionary] = [
	{
		"name": "Bosque",
		"texture": "res://arte/worlds/bosque.png",
		"scene": "res://escenas/mundos/bosque/BosqueLevelSelect.tscn"
	},
	{
		"name": "Nieve",
		"texture": "res://arte/worlds/nieve.png",
		"scene": "res://escenas/mundos/nieve/NieveLevelSelect.tscn"
	},
	{
		"name": "Ciudad",
		"texture": "res://arte/worlds/ciudad.png",
		"scene": "res://escenas/mundos/ciudad/CiudadLevelSelect.tscn"
	},
	{
		"name": "Mar",
		"texture": "res://arte/worlds/mar.png",
		"scene": "res://escenas/mundos/mar/MarLevelSelect.tscn"
	}
]

# ------------------ Referencias a UI ------------------
@onready var title_lbl: Label = $"MarginContainer/VBoxContainer/Title"

# Tarjetas del grid (ajusta si tus nombres/rutas difieren)
@onready var card_bosque: Button = $"MarginContainer/VBoxContainer/GridContainer/CardBosque"
@onready var card_nevado: Button = $"MarginContainer/VBoxContainer/GridContainer/CardNevado"
@onready var card_ciudad: Button = $"MarginContainer/VBoxContainer/GridContainer/CardCiudad"
@onready var card_mar:    Button = $"MarginContainer/VBoxContainer/GridContainer/CardMar"

# Botón VOLVER (según tu captura: VBoxContainer/HBoxContainer/ButtonVolver)
@onready var btn_volver: Button = $"MarginContainer/VBoxContainer/HBoxContainer/ButtonVolver"

# SFX / Diálogo (opcionales)
@onready var sfx_hover: AudioStreamPlayer = get_node_or_null("SFXHover") as AudioStreamPlayer
@onready var sfx_click: AudioStreamPlayer = get_node_or_null("SFXClick") as AudioStreamPlayer
@onready var not_ready_dialog: AcceptDialog = get_node_or_null("NotReadyDialog") as AcceptDialog

# ------------------ Ciclo de vida ------------------
func _ready() -> void:
	_configurar_titulo()
	_configurar_tarjetas()
	_conectar_signals()
	_configurar_feedback([card_bosque, card_nevado, card_ciudad, card_mar])

	if is_instance_valid(card_bosque):
		card_bosque.grab_focus()

# ------------------ Título ------------------
func _configurar_titulo() -> void:
	if title_lbl:
		title_lbl.text = "SELECCIONA EL MUNDO"
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

# ------------------ Tarjetas ------------------
func _configurar_tarjetas() -> void:
	var cards: Array[Button] = [card_bosque, card_nevado, card_ciudad, card_mar]

	for i in range(cards.size()):
		var btn: Button = cards[i]
		if btn == null:
			continue

		var data: Dictionary = WORLDS[i]

		# Texto
		btn.text = String(data.get("name", "Mundo"))
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS

		# Icono opcional
		var tex_path: String = String(data.get("texture", ""))
		if tex_path != "" and ResourceLoader.exists(tex_path):
			var tex: Texture2D = load(tex_path) as Texture2D
			if tex:
				btn.icon = tex
				btn.expand_icon = true
				btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER

		# Accesibilidad y tamaño
		btn.focus_mode = Control.FOCUS_ALL
		btn.tooltip_text = "Entrar a %s" % btn.text
		btn.custom_minimum_size = Vector2(300, 420)

# ------------------ Conexiones ------------------
func _conectar_signals() -> void:
	if is_instance_valid(card_bosque):
		card_bosque.pressed.connect(func(): _on_world_pressed(0))
	if is_instance_valid(card_nevado):
		card_nevado.pressed.connect(func(): _on_world_pressed(1))
	if is_instance_valid(card_ciudad):
		card_ciudad.pressed.connect(func(): _on_world_pressed(2))
	if is_instance_valid(card_mar):
		card_mar.pressed.connect(func(): _on_world_pressed(3))

	# Volver al MENÚ PRINCIPAL
	if is_instance_valid(btn_volver):
		btn_volver.pressed.connect(_on_volver_pressed)

# ------------------ Acción al pulsar tarjeta ------------------
func _on_world_pressed(index: int) -> void:
	if index < 0 or index >= WORLDS.size():
		push_warning("Índice de mundo fuera de rango: %d" % index)
		return

	if sfx_click:
		sfx_click.play()

	var scene_path: String = String(WORLDS[index].get("scene", ""))
	if scene_path != "" and ResourceLoader.exists(scene_path):
		var err := get_tree().change_scene_to_file(scene_path)
		if err != OK:
			push_error("Error al cambiar de escena: %s (código %d)" % [scene_path, err])
	else:
		if is_instance_valid(not_ready_dialog):
			not_ready_dialog.title = "En construcción"
			not_ready_dialog.dialog_text = "Este mundo todavía se está construyendo. 🌱"
			not_ready_dialog.popup_centered()
		else:
			push_warning("La escena del mundo aún no está lista: %s" % scene_path)

# ------------------ Acción VOLVER ------------------
func _on_volver_pressed() -> void:
	var main_menu_path := "res://escenas/MainMenu.tscn"
	if ResourceLoader.exists(main_menu_path):
		get_tree().change_scene_to_file(main_menu_path)
	else:
		push_error("No se encontró la escena del Menú Principal: %s" % main_menu_path)

# ------------------ Feedback hover/foco ------------------
func _configurar_feedback(cards: Array[Button]) -> void:
	for b in cards:
		if b == null:
			continue
		b.scale = Vector2.ONE

		# Hover ratón
		b.mouse_entered.connect(func() -> void:
			_animar_pop(b, true)
			if sfx_hover: sfx_hover.play()
		)
		b.mouse_exited.connect(func() -> void:
			_animar_pop(b, false)
		)

		# Foco teclado/mando
		b.focus_entered.connect(func() -> void:
			_animar_pop(b, true)
			if sfx_hover: sfx_hover.play()
		)
		b.focus_exited.connect(func() -> void:
			_animar_pop(b, false)
		)

func _animar_pop(b: Control, crecer: bool) -> void:
	var target := Vector2(1.05, 1.05) if crecer else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(b, "scale", target, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
