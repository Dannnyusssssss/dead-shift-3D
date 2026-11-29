extends GutTest
@warning_ignore_start("unsafe_call_argument")
## Arranque y pantalla de inicio: el aviso de edad sale una vez por sesión antes del menú;
## CONTINUAR solo aparece con partida guardada; NUEVA PARTIDA pide confirmación si se perdería la
## guardada, luego la dificultad, corta a negro y pasa por la intro; Esc en la dificultad vuelve
## a la lista; la pausa vuelve al menú y una partida nueva tras morir no hereda nada.

const MAIN_SCRIPT: GDScript = preload("res://game/main.gd")


func after_each() -> void:
	GameState.next_difficulty = Difficulty.EASY
	GameState.forced_seed = -1
	GameState.set_paused(false)
	InputRouter.gameplay_active = false
	InputRouter.release_capture()
	SaveStore.delete_game()
	ContentNotice.shown = true


func _make_menu(with_notice: bool = false) -> Control:
	SaveStore.delete_game()
	GameState.forced_seed = 3
	ContentNotice.shown = not with_notice
	var menu: Control = MAIN_SCRIPT.new()
	add_child_autofree(menu)
	await wait_frames(2)
	return menu


func _title(menu: Control) -> TitleScreen:
	return menu.get("_title")


## Elige una dificultad, espera el corte a negro y salta la intro.
func _start_new(menu: Control, difficulty_id: String) -> void:
	_title(menu).call("_on_difficulty", difficulty_id)
	await wait_seconds(TitleScreen.CUT_HOLD + 0.2)
	for child: Node in menu.get_children():
		if child is Intro:
			(child as Intro).skip()
	await wait_physics_frames(3)


func test_content_notice_comes_first_once_per_session() -> void:
	var menu := await _make_menu(true)
	var notice: ContentNotice = null
	for child: Node in menu.get_children():
		if child is ContentNotice:
			notice = child
	assert_not_null(notice, "primero el aviso de edad")
	assert_false(_title(menu).visible, "el menú espera al aviso")
	await notice.dismiss()
	await wait_frames(2)
	assert_true(ContentNotice.shown)
	assert_true(_title(menu).visible, "después, la pantalla de inicio")
	var again := await _make_menu(false)
	for child: Node in again.get_children():
		assert_false(child is ContentNotice, "no se repite en la misma sesión")
	assert_true(_title(again).visible)


func test_continue_only_with_a_saved_game() -> void:
	var menu := await _make_menu()
	var title := _title(menu)
	var continue_item: MenuItem = title.get("_continue")
	assert_false(continue_item.visible, "sin partida no hay CONTINUAR")
	var focused := menu.get_viewport().gui_get_focus_owner()
	assert_eq(focused, title.get("_new_game"), "el foco empieza en NUEVA PARTIDA")
	SaveStore.save_game({"version": 1})
	title.refresh()
	assert_true(continue_item.visible, "con partida aparece CONTINUAR")
	assert_eq(menu.get_viewport().gui_get_focus_owner(), continue_item, "y tiene el foco")


func test_new_game_asks_for_difficulty_then_starts_with_it() -> void:
	var menu := await _make_menu()
	var title := _title(menu)
	var main_list: Control = title.get("_list")
	var choice: Control = title.get("_difficulties")
	assert_true(main_list.visible)
	assert_false(choice.visible)
	title.call("_on_new_game")
	assert_false(main_list.visible, "la lista se esconde")
	assert_true(choice.visible, "se elige la dificultad")
	assert_null(menu.get("_game"), "todavía no empieza")
	title.refresh()
	assert_true(main_list.visible, "ATRÁS regresa a la lista")
	title.call("_on_new_game")
	title.call("_on_difficulty", Difficulty.MEDIUM)
	await wait_seconds(TitleScreen.CUT_HOLD + 0.2)
	var black: ColorRect = title.get("_black")
	assert_eq(black.color.a, 1.0, "corte a negro")
	var intro: Intro = null
	for child: Node in menu.get_children():
		if child is Intro:
			intro = child
	assert_not_null(intro, "antes de la partida va la intro")
	assert_false(title.visible, "la pantalla de inicio se cierra")
	assert_null(menu.get("_game"), "durante la intro todavía no hay partida")
	intro.skip()
	await wait_physics_frames(3)
	assert_not_null(menu.get("_game"), "la partida empezó")
	assert_eq(GameState.difficulty.id(), Difficulty.MEDIUM)
	assert_eq(GameState.rescue.state, RescueClock.STATE_IDLE)


func test_new_game_over_a_save_asks_first() -> void:
	var menu := await _make_menu()
	SaveStore.save_game({"version": 1})
	var title := _title(menu)
	title.refresh()
	title.call("_on_new_game")
	var dialog: ConfirmDialog = title.get("_confirm")
	assert_true(dialog.visible, "pide confirmación")
	var choice: Control = title.get("_difficulties")
	assert_false(choice.visible)
	var cancel: MenuItem = dialog.get("_cancel")
	assert_eq(menu.get_viewport().gui_get_focus_owner(), cancel, "la opción segura tiene el foco")
	dialog.call("_on_cancel")
	assert_false(dialog.visible)
	assert_false(choice.visible, "cancelar no sigue")
	assert_true(SaveStore.has_game(), "la partida sigue guardada")
	title.call("_on_new_game")
	dialog.call("_on_accept")
	assert_true(choice.visible, "aceptar pasa a la dificultad")


## Esc en la elección de dificultad vuelve a la lista principal.
func test_escape_leaves_difficulty_choice() -> void:
	var menu := await _make_menu()
	var title := _title(menu)
	title.call("_on_new_game")
	var choice: MenuList = title.get("_difficulties")
	assert_true(choice.visible)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	choice.call("_unhandled_input", cancel)
	assert_false(choice.visible)
	assert_true((title.get("_list") as Control).visible, "Esc vuelve a la lista")


## Morir y volver al último guardado: la partida nueva no hereda nada de la anterior. Antes, la
## partida vieja seguía en el árbol al crear la nueva y la barra del jefe de la planta baja
## mostraba al jefe herido de la partida anterior.
func test_continue_after_death_starts_clean() -> void:
	var menu := await _make_menu()
	await _start_new(menu, Difficulty.EASY)
	await wait_frames(40)
	var old_game: Game = menu.get("_game")
	assert_not_null(old_game)
	assert_true(SaveStore.has_game(), "autoguardado en la sala de seguridad")
	var old_boss := get_tree().get_first_node_in_group("boss") as Boss
	old_boss.boss_state = Boss.B_CHASE
	old_boss.take_hit(120.0, old_boss.global_position, true)
	EventBus.boss_changed.emit()
	old_game.level.player.receive_toxic_damage(1000.0)
	await wait_physics_frames(3)
	assert_true(old_game.finished, "el jugador murió")
	menu.call("_continue_from_save")
	await wait_physics_frames(6)
	assert_false(is_instance_valid(old_game), "la partida vieja se liberó")
	var new_game: Game = menu.get("_game")
	assert_not_null(new_game)
	assert_ne(new_game, old_game)
	var bosses := get_tree().get_nodes_in_group("boss")
	assert_eq(bosses.size(), 1, "solo existe el jefe de la partida cargada")
	var boss := bosses[0] as Boss
	assert_eq(boss.boss_state, Boss.B_IDLE)
	assert_almost_eq(boss.model.health_fraction(), 1.0, 0.001, "vida completa")
	var bar := _find_boss_bar(new_game)
	assert_not_null(bar)
	var name_label: Label = bar.get("_name")
	assert_false(name_label.visible, "sin barra del jefe en la planta baja")
	assert_false(new_game.finished)
	assert_gt(GameState.player.health, 0.0)
	assert_eq(GameState.rescue.state, RescueClock.STATE_IDLE)


func _find_boss_bar(root: Node) -> BossBar:
	for node: Node in root.find_children("*", "VBoxContainer", true, false):
		if node is BossBar:
			return node
	return null


## «Volver al inicio» en la pausa pide un segundo toque y después cierra la partida y muestra
## la pantalla de inicio.
func test_pause_returns_to_main_menu_after_confirming() -> void:
	var menu := await _make_menu()
	await _start_new(menu, Difficulty.EASY)
	var game: Game = menu.get("_game")
	assert_not_null(game)
	GameState.set_paused(true)
	var pause: PauseMenu = null
	for node: Node in game.find_children("*", "Control", true, false):
		if node is PauseMenu:
			pause = node
	pause.call("_on_main_menu")
	await wait_frames(2)
	assert_eq(menu.get("_game"), game, "el primer toque solo pide confirmación")
	pause.call("_on_main_menu")
	await wait_physics_frames(4)
	assert_null(menu.get("_game"), "la partida se cerró")
	assert_false(is_instance_valid(game))
	var title := _title(menu)
	assert_true(title.visible, "se ve la pantalla de inicio")
	assert_true((title.get("_list") as Control).visible)
	assert_not_null(title.get("_backdrop"), "con su fondo en vivo")
	assert_false(GameState.paused)


## La tecla que salta la intro (Esc) sigue «recién pulsada» en el fotograma en que se crea la
## partida: no debe abrir la pausa. Una pulsación posterior sí la abre.
func test_pause_ignores_key_from_creation_frame() -> void:
	InputRouter.gameplay_active = true
	Input.action_press(&"pause")
	var pause := PauseMenu.new()
	add_child_autofree(pause)
	pause.call("_process", 0.0)
	assert_false(GameState.paused, "la tecla del fotograma de creación no pausa")
	Input.action_release(&"pause")
	await wait_process_frames(2)
	Input.action_press(&"pause")
	await wait_process_frames(2)
	Input.action_release(&"pause")
	assert_true(GameState.paused, "una pulsación posterior sí pausa")


## Si se pausa mientras el guardia despierta, el menú de pausa se dibuja encima del negro del
## despertar (antes quedaba tapado y la pantalla se veía negra sin responder).
func test_wake_up_overlay_stays_below_pause_menu() -> void:
	var menu := await _make_menu()
	await _start_new(menu, Difficulty.EASY)
	var game: Game = menu.get("_game")
	var ui := game.get_node("UI") as CanvasLayer
	game.call("_begin_wake_up", ui)
	var black: Control = game.get("_wake_black")
	var caption: Control = game.get("_wake_caption")
	var pause: PauseMenu = game.get("_pause_menu")
	assert_lt(black.get_index(), pause.get_index(), "el negro va debajo de la pausa")
	assert_lt(caption.get_index(), pause.get_index(), "el texto va debajo de la pausa")
	game.call("_end_wake_up")


## El clic en «Continuar» de la pausa no dispara al volver al juego: ese clic queda tragado
## (ataque y apuntar no cuentan) hasta soltar el ratón.
func test_continue_click_does_not_attack() -> void:
	InputRouter.gameplay_active = true
	GameState.set_paused(true)
	var pause := PauseMenu.new()
	add_child_autofree(pause)
	pause.call("_on_continue")
	assert_false(GameState.paused)
	assert_true(InputRouter.get("_swallow_click"), "el clic de «Continuar» queda tragado")
	assert_false(InputRouter.is_pressed(&"attack"))
	InputRouter.set("_swallow_click", false)
