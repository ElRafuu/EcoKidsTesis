extends Pregunta
class_name PreguntaVF

@export var respuesta_correcta: bool = true

func _init() -> void:
	tipo = "verdadero_falso"

func es_correcta(valor) -> bool:
	return bool(valor) == respuesta_correcta

func obtener_correcta():
	return respuesta_correcta
