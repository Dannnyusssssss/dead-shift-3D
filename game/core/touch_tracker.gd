class_name TouchTracker
extends RefCounted
## Sigue cada dedo por su índice y da cuánto se movió desde su última posición conocida.
## No usa el desplazamiento que trae el evento: en el navegador, con varios dedos, el motor lo
## calcula contra la posición de otro dedo y la cámara salta. Un salto mayor que «max_step» en
## un solo evento se recorta (un dedo no recorre media pantalla en un fotograma).

## Desplazamiento máximo aceptado por evento (unidades de la interfaz; 0 = sin tope).
var max_step: float = 0.0

## Índice del dedo -> última posición.
var _last: Dictionary = {}


## Un dedo se apoya en «position».
func down(index: int, position: Vector2) -> void:
	_last[index] = position


## El dedo se movió a «position»: devuelve el desplazamiento desde la última posición. Un dedo
## que no se vio apoyarse (el evento de apoyo se perdió) empieza aquí y devuelve cero.
func move(index: int, position: Vector2) -> Vector2:
	if not _last.has(index):
		_last[index] = position
		return Vector2.ZERO
	var previous: Vector2 = _last[index]
	_last[index] = position
	var delta := position - previous
	if max_step > 0.0:
		delta = delta.limit_length(max_step)
	return delta


## El dedo se levantó.
func up(index: int) -> void:
	_last.erase(index)


## Olvida todos los dedos.
func clear() -> void:
	_last.clear()


## Verdadero si el dedo está apoyado.
func has(index: int) -> bool:
	return _last.has(index)


## Última posición del dedo (cero si no está apoyado).
func position_of(index: int) -> Vector2:
	var found: Variant = _last.get(index, Vector2.ZERO)
	return found as Vector2
