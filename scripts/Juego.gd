extends Node2D

# ========= Configuración general =========
@export var escena_basura: PackedScene                # Asigna Trash.tscn en el Inspector
@export var limites_mapa: Rect2 = Rect2(Vector2(64, 64), Vector2(1024, 576))

@export var duracion_ronda_seg: int = 90
@export var intervalo_spawn_base: float = 2.0
@export var intervalo_spawn_min: float = 1.0
@export var paso_dificultad_seg: float = 20.0
@export var max_basuras: int = 50

# ========= Parámetros de limpieza =========
@export var limpieza_inicial: float = 70.0
@export var contaminacion_por_seg: float = 5.0
@export var contaminacion_por_basura: float = 0.35
@export var limpieza_por_recoger: float = 8.0

# ========= Referencias de escena (ajusta los paths si cambian) =========
@onready var contenedor_basura: Node = $TrashContainer
@onready var temporizador_spawn: Timer = $SpawnTimer
@onready var temporizador_ronda: Timer = $RoundTimer
@onready var temporizador_dificultad: Timer = $DifficultyTimer
@onready var hud: Node = $HUD   # CanvasLayer con HUD.gd

# ========= Estado de ronda =========
var rng := RandomNumberGenerator.new()
var limpieza: float
var seg_restantes: int
var muestras_limpieza := 0
var limpieza_acumulada := 0.0
var ronda_activa := false
var intervalo_spawn_actual := 0.0

func _ready() -> void:
	get_tree().paused = false
	add_to_group("juego")
	rng.randomize()
	_conectar_timers()
	_conectar_hud()
	_iniciar_ronda()

func _process(delta: float) -> void:
	if not ronda_activa:
		return
	# contaminación continua + por cantidad de basura en escena
	var n_basura := contenedor_basura.get_child_count()
	var delta_cont := contaminacion_por_seg * delta + float(n_basura) * contaminacion_por_basura * delta
	limpieza = clampf(limpieza - delta_cont, 0.0, 100.0)
	_hud_set_limpieza(limpieza)
	if limpieza <= 0.0:
		_end_ronda(false)

# ========= Conexiones =========
func _conectar_timers() -> void:
	temporizador_spawn.timeout.connect(_spawn_basura)
	temporizador_ronda.timeout.connect(_tick_ronda)
	temporizador_dificultad.timeout.connect(_subir_dificultad)

func _conectar_hud() -> void:
	if hud:
		if hud.has_signal("retry_requested"):        hud.connect("retry_requested", Callable(self, "_on_hud_retry"))
		if hud.has_signal("select_world_requested"): hud.connect("select_world_requested", Callable(self, "_on_hud_select_world"))
		if hud.has_signal("config_requested"):       hud.connect("config_requested", Callable(self, "_on_hud_config"))
		if hud.has_signal("exit_requested"):         hud.connect("exit_requested", Callable(self, "_on_hud_exit"))

# ========= Ciclo de ronda =========
func _iniciar_ronda() -> void:
	# Limpia HUD visualmente
	if hud and hud.has_method("reset_overlays"):
		hud.reset_overlays()
	# Estado
	limpieza = limpieza_inicial
	seg_restantes = duracion_ronda_seg
	muestras_limpieza = 0
	limpieza_acumulada = 0.0
	ronda_activa = true
	intervalo_spawn_actual = intervalo_spawn_base
	_limpiar_basuras()
	# HUD inicial
	_hud_set_estado("")
	_hud_set_stars(0)
	_hud_set_limpieza(limpieza)
	_hud_set_tiempo(seg_restantes)
	# Timers
	temporizador_spawn.one_shot = false
	temporizador_spawn.wait_time = intervalo_spawn_actual
	temporizador_spawn.start()

	temporizador_ronda.one_shot = false
	temporizador_ronda.wait_time = 1.0
	temporizador_ronda.start()

	temporizador_dificultad.one_shot = false
	temporizador_dificultad.wait_time = paso_dificultad_seg
	temporizador_dificultad.start()

func _tick_ronda() -> void:
	if not ronda_activa:
		return
	seg_restantes -= 1
	_hud_set_tiempo(seg_restantes)
	limpieza_acumulada += clampf(limpieza, 0.0, 100.0)
	muestras_limpieza += 1
	if seg_restantes <= 0:
		_end_ronda(true)

func _subir_dificultad() -> void:
	intervalo_spawn_actual = maxf(intervalo_spawn_min, intervalo_spawn_actual - 0.25)
	temporizador_spawn.wait_time = intervalo_spawn_actual

func _end_ronda(victoria: bool) -> void:
	if not ronda_activa:
		return
	ronda_activa = false
	temporizador_spawn.stop()
	temporizador_ronda.stop()
	temporizador_dificultad.stop()

	var limpieza_media: float = (limpieza_acumulada / float(muestras_limpieza)) if muestras_limpieza > 0 else limpieza
	var estrellas := _estrellas_por_limpieza(limpieza_media)

	_hud_set_stars(estrellas)
	_hud_set_estado("")
	# HUD muestra resultados y pausa el juego
	if hud and hud.has_method("show_results"):
		hud.show_results(victoria, estrellas, limpieza_media)

# ========= Spawner / Basura =========
func _spawn_basura() -> void:
	if escena_basura == null:
		push_warning("Asigna 'escena_basura' (Trash.tscn) en el Inspector del nodo Juego.")
		return
	if contenedor_basura.get_child_count() >= max_basuras:
		return

	var basura := escena_basura.instantiate()
	if basura is Node2D:
		basura.position = _punto_aleatorio()
	# anim de aparición (si el script de la basura la implementa)
	if basura.has_method("play_appear"):
		basura.call_deferred("play_appear")
	# escuchar recogida
	if basura.has_signal("collected"):
		basura.collected.connect(_al_recoger_basura)
	contenedor_basura.add_child(basura)

func collect_nearby() -> void:
	# Llamado por Player.gd al presionar "recoger" / ui_accept
	if not ronda_activa:
		return
	for c in contenedor_basura.get_children():
		if c.has_method("try_collect") and c.try_collect():
			break  # recoge una por pulsación

func _al_recoger_basura() -> void:
	limpieza = clampf(limpieza + limpieza_por_recoger, 0.0, 100.0)
	_hud_set_limpieza(limpieza)

func _punto_aleatorio() -> Vector2:
	return Vector2(
		rng.randf_range(limites_mapa.position.x, limites_mapa.position.x + limites_mapa.size.x),
		rng.randf_range(limites_mapa.position.y, limites_mapa.position.y + limites_mapa.size.y)
	)

func _limpiar_basuras() -> void:
	for c in contenedor_basura.get_children():
		c.queue_free()

# ========= Utilidades HUD =========
func _hud_set_limpieza(v: float) -> void:
	if hud and hud.has_method("set_limpieza"):
		hud.set_limpieza(v)

func _hud_set_tiempo(seg: int) -> void:
	if hud and hud.has_method("set_tiempo"):
		hud.set_tiempo(seg)

func _hud_set_estado(txt: String) -> void:
	if hud and hud.has_method("set_estado"):
		hud.set_estado(txt)

func _hud_set_stars(n: int) -> void:
	if hud and hud.has_method("set_stars"):
		hud.set_stars(n)

# ========= Cálculo de estrellas =========
func _estrellas_por_limpieza(avg: float) -> int:
	if avg >= 90.0:
		return 3
	if avg >= 75.0:
		return 2
	if avg >= 60.0:
		return 1
	return 0

# ========= Callbacks HUD =========
func _on_hud_retry() -> void:
	# Quita overlays y reinicia ronda
	get_tree().paused = false
	if hud and hud.has_method("hide_results"): hud.hide_results()
	if hud and hud.has_method("hide_pause"):   hud.hide_pause()
	_iniciar_ronda()

func _on_hud_select_world() -> void:
	# Aquí cargarías tu selector de ambientes/escenas
	get_tree().paused = false
	if hud and hud.has_method("reset_overlays"): hud.reset_overlays()
	print("Ir al selector de ambientes...")

func _on_hud_config() -> void:
	print("Abrir configuración…")

func _on_hud_exit() -> void:
	get_tree().paused = false
	get_tree().quit()
