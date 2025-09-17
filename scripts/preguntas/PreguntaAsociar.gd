extends Pregunta
class_name PreguntaAsociar

# Cada par: { "termino": String, "definicion": String }
@export var pares: Array[Dictionary] = []

func _init() -> void:
	tipo = "asociar"

func es_correcta(parejas: Array[Vector2i]) -> bool:
	for p in parejas:
		if p.x != p.y:
			return false
	return true

func obtener_correcta():
	var r: Array[Vector2i] = []
	for i in pares.size():
		r.append(Vector2i(i, i))
	return r
