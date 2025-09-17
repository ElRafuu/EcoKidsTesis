extends Pregunta
class_name PreguntaOpcionMultiple

@export var opciones: Array[String] = []
@export var indice_correcta: int = 0

func _init() -> void:
	tipo = "opcion_multiple"

func es_correcta(indice) -> bool:
	return int(indice) == indice_correcta

func obtener_correcta():
	return indice_correcta
