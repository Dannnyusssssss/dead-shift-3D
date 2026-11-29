class_name TitleBackdrop
extends Node3D
## Fondo en vivo de la pantalla de inicio: un pasillo del centro comercial a oscuras, armado con
## las piezas del kit del juego (suelo, paredes, escaparates, persianas, paneles de luz rotos y
## decorado). La cámara avanza y retrocede muy despacio con un leve balanceo (quieta con
## «Reducir movimiento»), la linterna parpadea de vez en cuando (nunca con «Reducir destellos»)
## y hay niebla y polvo en el aire. Si va lento, primero baja la resolución de la escena 3D (la
## interfaz sigue nítida: bajar los píxeles del lienzo emborronaba también el texto) y, si aun
## así no da, pide pasar a la imagen fija (fallback_requested).

signal fallback_requested

## Medidas del pasillo (m): medio ancho, alto y extremos a lo largo de -Z.
const HALF_WIDTH: float = 2.6
const HEIGHT: float = 3.6
const NEAR_Z: float = 4.0
const FAR_Z: float = -34.0
## Cámara: punto de partida, recorrido de ida y vuelta (m) y segundos por vuelta.
const CAMERA_START: Vector3 = Vector3(0.35, 1.58, 2.0)
const CAMERA_TRAVEL: float = 1.6
const CAMERA_PERIOD: float = 46.0
const CAMERA_SWAY_DEG: float = 1.6
const CAMERA_PITCH_DEG: float = -3.0
## Linterna (como la del jugador, algo más abierta).
const TORCH_MOUNT: Vector3 = Vector3(0.22, -0.3, 0.05)
const TORCH_ENERGY: float = 2.6
const TORCH_RANGE: float = 22.0
const TORCH_ANGLE: float = 34.0
## Polvo: motas, caja alrededor de la cámara donde flotan y velocidad de deriva (m/s).
const DUST_COUNT: int = 70
const DUST_BOX: Vector3 = Vector3(3.2, 2.2, 7.0)
const DUST_DRIFT: float = 0.06
const BACKGROUND: Color = Color(0.02, 0.02, 0.03)
const FOG_COLOR: Color = Color(0.05, 0.05, 0.07)
## Factor por el que se multiplica la escala de la escena 3D al bajar la resolución.
const LOW_SCALE_FACTOR: float = 0.6

## Etapa de rendimiento: 0 = normal, 1 = escena 3D reducida, 2 = imagen fija pedida.
var stage: int = 0

var _camera: Camera3D = null
var _torch: SpotLight3D = null
var _lamps: Array[OmniLight3D] = []
var _dust: MultiMeshInstance3D = null
var _dust_points: PackedVector3Array = PackedVector3Array()
var _flicker: FlickerPattern = null
var _governor: QualityGovernor = QualityGovernor.new()
var _time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _dark: bool = false


func _ready() -> void:
	_rng.seed = 7
	_flicker = FlickerPattern.new(11)
	_build_environment()
	_build_corridor()
	_build_lights()
	_build_dust()
	_place_camera(0.0)


## La linterna se apaga de golpe y las lámparas también (al empezar una partida).
func cut() -> void:
	_dark = true
	_torch.visible = false
	for lamp: OmniLight3D in _lamps:
		lamp.visible = false


func _process(delta: float) -> void:
	_time += delta
	if not Settings.get_bool("reduce_motion"):
		_place_camera(_time)
	if not _dark:
		var level := 1.0 if Settings.get_bool("reduce_flashes") else _flicker.step(delta)
		_torch.light_energy = TORCH_ENERGY * level
	_move_dust(delta)
	if stage < 2 and _governor.tick(delta):
		if stage == 0:
			_lower_resolution()
		else:
			stage = 2
			fallback_requested.emit()


## Primera bajada: la escena 3D se dibuja a menos resolución; la interfaz no cambia. Al cerrar
## la pantalla de inicio, Settings.apply_quality devuelve la escala de la calidad elegida.
func _lower_resolution() -> void:
	stage = 1
	var viewport := get_viewport()
	viewport.scaling_3d_scale = viewport.scaling_3d_scale * LOW_SCALE_FACTOR


## Posición de la cámara en el instante «time» (vuelve al punto de partida cada vuelta).
static func camera_transform(time: float) -> Transform3D:
	var phase := time / CAMERA_PERIOD * TAU
	var offset := Vector3(0.0, sin(phase * 3.0) * 0.015, -(1.0 - cos(phase)) * 0.5 * CAMERA_TRAVEL)
	var yaw := deg_to_rad(sin(phase * 2.0) * CAMERA_SWAY_DEG)
	var basis := Basis.from_euler(Vector3(deg_to_rad(CAMERA_PITCH_DEG), yaw, 0.0))
	return Transform3D(basis, CAMERA_START + offset)


func _place_camera(time: float) -> void:
	_camera.transform = camera_transform(time)


func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.3, 0.32, 0.38)
	environment.ambient_light_energy = 0.22
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = FOG_COLOR
	environment.fog_density = 0.07
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.far = 60.0
	add_child(_camera)
	_camera.make_current()


## Pasillo: suelo, techo con paneles de luz (la mitad rotos), paredes con escaparates y
## persianas, puerta al fondo con su cartel de salida y decorado tirado.
func _build_corridor() -> void:
	var builder := Kit.Builder.new()
	var length := NEAR_Z - FAR_Z
	var mid_z := (NEAR_Z + FAR_Z) * 0.5
	var floor_rect := Rect2(-HALF_WIDTH, FAR_Z, HALF_WIDTH * 2.0, length)
	var no_holes: Array[Rect2] = []
	Kit.add_slab(
		builder, floor_rect, no_holes, 0.0, Kit.surface("tiles_marble", Color(0.62, 0.6, 0.58))
	)
	Kit.add_slab(
		builder,
		floor_rect,
		no_holes,
		HEIGHT + Kit.SLAB_THICKNESS,
		Kit.surface("ceiling_tiles", Color(0.7, 0.7, 0.72))
	)
	var wall := Kit.surface("plaster", Color(0.55, 0.55, 0.58))
	for side: float in [-1.0, 1.0]:
		var x := side * HALF_WIDTH
		var openings: Array[Array] = []
		var cursor := 2.0
		while cursor + 4.0 < length:
			openings.append([cursor, cursor + 3.4, Kit.WINDOW_SILL, Kit.WINDOW_TOP, true])
			cursor += 6.0
		Kit.add_wall(builder, Vector3(x, 0, NEAR_Z), Vector3(x, 0, FAR_Z), HEIGHT, openings, wall)
		_add_shops(builder, side, openings)
	var end_openings: Array[Array] = [
		[HALF_WIDTH - 0.8, HALF_WIDTH + 0.8, 0.0, Kit.DOOR_HEIGHT, false]
	]
	Kit.add_wall(
		builder,
		Vector3(-HALF_WIDTH, 0, FAR_Z),
		Vector3(HALF_WIDTH, 0, FAR_Z),
		HEIGHT,
		end_openings,
		wall
	)
	builder.add_box(
		Vector3(0, Kit.DOOR_HEIGHT + 0.25, FAR_Z + 0.12),
		Vector3(0.7, 0.22, 0.04),
		Kit.emissive(FloorSection.EXIT_SIGN_COLOR),
		false
	)
	_add_ceiling_panels(builder)
	_add_clutter(builder, mid_z)
	add_child(builder.build("TitleCorridor"))


## Detrás de cada escaparate, una tienda oscura: persiana bajada o fondo con algún mueble.
func _add_shops(builder: Kit.Builder, side: float, openings: Array[Array]) -> void:
	var shutter := Kit.surface("corrugated", Color(0.42, 0.42, 0.44))
	var dark := Kit.gray(0.06)
	var index := 0
	for opening: Array in openings:
		var from: float = opening[0]
		var to: float = opening[1]
		var z_center := NEAR_Z - (from + to) * 0.5
		var x_back := side * (HALF_WIDTH + 3.0)
		builder.add_box(
			Vector3(x_back, HEIGHT * 0.5, z_center), Vector3(0.2, HEIGHT, to - from + 2.0), dark
		)
		if index % 2 == 0:
			builder.add_box(
				Vector3(
					side * (HALF_WIDTH + 0.25), (Kit.WINDOW_SILL + Kit.WINDOW_TOP) * 0.5, z_center
				),
				Vector3(0.06, Kit.WINDOW_TOP - Kit.WINDOW_SILL, to - from),
				shutter
			)
		else:
			var shelf := Transform3D(
				Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * (HALF_WIDTH + 2.4), 0, z_center)
			)
			builder.add_model(shelf, "shelf_large")
		index += 1


func _add_ceiling_panels(builder: Kit.Builder) -> void:
	var lit := Kit.emissive(Color(0.5, 0.54, 0.58))
	var broken := Kit.gray(0.2)
	var z := NEAR_Z - 2.0
	var index := 0
	while z > FAR_Z + 1.0:
		# El primero encendido queda lejos de la cámara (de cerca deslumbraba arriba).
		var mat := lit if index % 3 == 2 else broken
		builder.add_box(Vector3(0, HEIGHT - 0.02, z), Vector3(1.2, 0.04, 0.6), mat, false)
		z -= 4.0
		index += 1


## Decorado: carro volcado, banco, papelera, cajas y papeles por el suelo.
func _add_clutter(builder: Kit.Builder, mid_z: float) -> void:
	var pieces: Array[Array] = [
		["fallen_cart", Vector3(-1.2, 0, -6.5), 0.6],
		["bench", Vector3(1.9, 0, -10.0), PI * 0.5],
		["bin", Vector3(-2.1, 0, -3.0), 0.0],
		["clutter_debris", Vector3(0.6, 0, -4.2), 1.1],
		["clutter_papers", Vector3(-0.4, 0, -1.6), 0.3],
		["clutter_box", Vector3(1.6, 0, -15.0), 0.8],
		["planter", Vector3(-2.0, 0, mid_z), 0.0],
		["clutter_chair", Vector3(0.9, 0, -19.0), 2.2],
		["boxes_2", Vector3(-1.7, 0, -24.0), 0.4],
	]
	for piece: Array in pieces:
		var spot: Vector3 = piece[1]
		var yaw: float = piece[2]
		builder.add_model(Transform3D(Basis(Vector3.UP, yaw), spot), str(piece[0]))


func _build_lights() -> void:
	_torch = SpotLight3D.new()
	_torch.position = TORCH_MOUNT
	_torch.spot_range = TORCH_RANGE
	_torch.spot_angle = TORCH_ANGLE
	_torch.spot_attenuation = 0.8
	_torch.spot_angle_attenuation = 0.45
	_torch.light_color = Color(1.0, 0.95, 0.85)
	_torch.light_energy = TORCH_ENERGY
	_torch.shadow_enabled = false
	_camera.add_child(_torch)
	# Dos lámparas de techo que siguen encendidas, lejos y frías.
	for z: float in [-9.0, -21.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, HEIGHT - 0.6, z)
		lamp.omni_range = 7.0
		lamp.light_energy = 0.7
		lamp.light_color = FloorSection.LIGHT_COLOR
		lamp.shadow_enabled = false
		add_child(lamp)
		_lamps.append(lamp)


## Motas de polvo: cuadrados diminutos que solo se ven donde les da la luz.
func _build_dust() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.012, 0.012)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.85, 0.75, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = DUST_COUNT
	_dust = MultiMeshInstance3D.new()
	_dust.multimesh = multimesh
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)
	_dust_points.resize(DUST_COUNT)
	for i: int in DUST_COUNT:
		_dust_points[i] = Vector3(
			_rng.randf_range(-DUST_BOX.x, DUST_BOX.x) * 0.5,
			_rng.randf_range(0.3, 0.3 + DUST_BOX.y),
			_rng.randf_range(-DUST_BOX.z, 0.0)
		)


## Las motas derivan despacio y miran a la cámara; las que salen de la caja vuelven por el
## otro lado.
func _move_dust(delta: float) -> void:
	var multimesh := _dust.multimesh
	var basis := _camera.global_transform.basis
	var origin := CAMERA_START
	for i: int in DUST_COUNT:
		var point := _dust_points[i]
		var wobble := sin(_time * 0.7 + float(i)) * DUST_DRIFT
		point += Vector3(wobble, -DUST_DRIFT * 0.4, wobble * 0.5) * delta
		if point.y < 0.3:
			point.y += DUST_BOX.y
		_dust_points[i] = point
		multimesh.set_instance_transform(i, Transform3D(basis, origin + point))
