class_name FlickerPattern
extends RefCounted
## Parpadeo ocasional de una luz (la linterna del fondo del menú): casi siempre encendida y, de
## vez en cuando, una racha corta de bajadas. Las bajadas de una racha van separadas al menos
## MIN_DIP_GAP segundos, así que nunca hay más de 3 por segundo. Con el azar inyectado (semilla)
## para poder reproducirlo en pruebas.

## Segundos de luz estable entre racha y racha (al azar entre los dos).
const CALM: Vector2 = Vector2(6.0, 14.0)
## Bajadas por racha (al azar, ambos incluidos) y cuánto dura cada una.
const DIPS: Vector2i = Vector2i(1, 3)
const DIP_TIME: float = 0.08
## Separación mínima entre el comienzo de dos bajadas: 0,36 s ⇒ menos de 3 por segundo.
const MIN_DIP_GAP: float = 0.36
## Nivel de la luz durante una bajada (1 = encendida del todo).
const DIP_LEVEL: float = 0.15

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Segundos hasta el comienzo de la próxima bajada.
var _wait: float = 0.0
## Bajadas que quedan en la racha actual (después de la que está en curso).
var _left: int = 0
## Segundos que le quedan a la bajada en curso (0 = ninguna).
var _dip: float = 0.0


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value
	_wait = _rng.randf_range(CALM.x, CALM.y)


## Avanza «delta» segundos y devuelve el nivel de la luz (DIP_LEVEL a 1).
func step(delta: float) -> float:
	if _dip > 0.0:
		_dip -= delta
		return DIP_LEVEL if _dip > 0.0 else 1.0
	_wait -= delta
	if _wait > 0.0:
		return 1.0
	_dip = DIP_TIME
	if _left > 0:
		_left -= 1
	else:
		_left = _rng.randi_range(DIPS.x, DIPS.y) - 1
	if _left > 0:
		_wait = MIN_DIP_GAP + _rng.randf_range(0.0, 0.2)
	else:
		_wait = _rng.randf_range(CALM.x, CALM.y)
	return DIP_LEVEL
