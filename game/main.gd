extends Control
## Arranque: aviso de edad y contenido (una vez por sesión), pantalla de inicio y partida.
## «Continuar» carga la partida guardada válida; «Nueva partida» (confirmada si se perdería la
## guardada y con la dificultad elegida) apaga la linterna del fondo, corta a negro y pasa por la
## intro. Al volver de la partida se muestra otra vez la pantalla de inicio. La tecla o el toque
## del aviso es el gesto que el navegador exige para el audio; el de un ítem del menú, el que
## exige para capturar el puntero.

const GAME_SCRIPT: GDScript = preload("res://game/game.gd")
## Sesión de medición del export del banco de rendimiento.
const BENCH_SCRIPT_PATH: String = "res://tests/bench/web_bench.gd"

var _title: TitleScreen = null
var _game: Game = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("bench"):
		_start_bench()
		return
	add_child(OrientationNotice.new())
	_title = TitleScreen.new()
	_title.visible = false
	add_child(_title)
	_title.continue_requested.connect(_on_continue)
	_title.new_game_requested.connect(_on_difficulty)
	if ContentNotice.shown:
		_title.open()
		return
	# El aviso también se lee en vertical.
	TitleScreen.portrait_ok = true
	var notice := ContentNotice.new()
	add_child(notice)
	notice.finished.connect(
		func() -> void:
			notice.queue_free()
			_title.open()
	)


## Solo en el export del banco de rendimiento (etiqueta «bench», que el export publicado no
## tiene y que además excluye la carpeta de pruebas): sin menú, arranca la sesión de medición.
func _start_bench() -> void:
	var script := load(BENCH_SCRIPT_PATH) as GDScript
	if script != null and script.can_instantiate():
		add_child(script.new() as Node)


## Partida guardada válida, o vacío si no hay o no se puede leer.
func _saved_run() -> Dictionary:
	if not SaveStore.has_game():
		return {}
	var result := SaveStore.load_game(GameState.CATALOG.save_context())
	return result.data if result.ok else {}


## wake_up: partida nueva justo después de la intro (empieza con el guardia despertando).
func _start_game(data: Dictionary, wake_up: bool = false) -> void:
	_title.close()
	_game = GAME_SCRIPT.new()
	_game.start_data = data
	_game.wake_up_on_start = wake_up
	_game.restart_requested.connect(_restart)
	_game.continue_requested.connect(_continue_from_save)
	_game.menu_requested.connect(_quit_to_menu)
	add_child(_game)
	InputRouter.request_capture()


func _on_continue() -> void:
	var saved := _saved_run()
	if saved.is_empty():
		_title.show_message(tr("msg_save_unreadable"))
		_title.refresh()
		return
	await _title.fade_to_black()
	_start_game(saved)


## Dificultad elegida: la linterna del fondo se apaga, corte a negro y la intro.
func _on_difficulty(difficulty_id: String) -> void:
	GameState.next_difficulty = difficulty_id
	await _title.cut_to_black()
	_play_intro()


## Intro de la historia antes de una partida nueva (se puede saltar); después, la partida.
func _play_intro() -> void:
	_title.close()
	var intro := Intro.new()
	intro.finished.connect(
		func() -> void:
			intro.queue_free()
			_start_game({}, true)
	)
	add_child(intro)


func _restart() -> void:
	await _close_game()
	_start_game({})


func _continue_from_save() -> void:
	var saved := _saved_run()
	await _close_game()
	if saved.is_empty():
		_show_menu()
		return
	_start_game(saved)


## Sale de la partida al menú principal (lo no guardado se pierde; la pausa ya lo confirmó).
func _quit_to_menu() -> void:
	InputRouter.gameplay_active = false
	InputRouter.release_capture()
	await _close_game()
	_show_menu()


## Cierra la partida en curso y espera a que se libere de verdad antes de volver. La partida
## nueva no puede convivir con la vieja ni un cuadro: sus nodos (el jefe, el jugador) seguirían
## en los grupos y conectados a las señales globales, y la interfaz nueva mostraba al jefe herido
## de la partida anterior.
func _close_game() -> void:
	GameState.set_paused(false)
	if _game == null:
		return
	var old := _game
	_game = null
	old.queue_free()
	await old.tree_exited
	# La liberación termina al final de este cuadro: se sigue en el siguiente.
	await get_tree().process_frame


func _show_menu() -> void:
	_title.open()
