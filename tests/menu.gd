extends "res://tests/smoke.gd"
## Navigation with real controls. No test data is written to the player's profile.


const Stage := preload("res://scripts/ui/title_stage.gd")


func _label(text: String) -> bool:
	for label: Label in get_tree().current_scene.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text == text:
			return true
	return false


func _camera_motion() -> void:
	var menu := get_tree().current_scene
	var stage := menu.get_node_or_null("TitleStage") as Stage
	if not stage:
		stage = Stage.new()
		menu.add_child(stage)
	# Freeze the idle sway to measure only the cursor's contribution.
	stage.set_process(false)
	var button := find_button("Graj")
	var fixed := button.get_global_rect()
	var size := get_viewport().get_visible_rect().size
	mouse_at(size * Vector2(0, 0.1))
	stage._move_camera(0.016)
	ok(stage._parallax < 0 and stage._parallax > -0.05, "łagodny początek ruchu")
	stage._move_camera(3.0)
	var left := stage._camera.position.x
	var yaw := stage._camera.rotation.y
	mouse_at(size * Vector2(1, 0.1))
	stage._move_camera(3.0)
	ok(absf(stage._camera.position.x - left - 0.14) < 0.001 and stage._camera.rotation.y < yaw, "kamera podąża w prawo")
	ok(button.get_global_rect() == fixed, "interfejs pozostaje nieruchomy")
	stage.notification(NOTIFICATION_WM_MOUSE_EXIT)
	stage._move_camera(3.0)
	ok(absf(stage._parallax) < 0.001, "kamera wraca po opuszczeniu okna")
	stage.set_process(true)


func _run() -> void:
	var real_profile := Settings.profile
	Settings.profile = Settings.empty_profile()
	Net.message = "Sesja zakończona"
	get_tree().change_scene_to_file(Net.MENU)
	await get_tree().scene_changed
	await frames(5)
	_camera_motion()
	ok(_label("Sesja zakończona") and Net.message == "", "komunikat o rozłączeniu")
	ok(find_button("Graj").has_focus(), "start od Graj")
	for title in ["Graj", "Progresja", "Kronika", "Ustawienia", "Wyjdź"]:
		ok(find_button(title) != null, "menu: " + title)
	for title in ["Graj solo", "Kooperacja", "Maestrie", "Drzewko progresji", "Poligon", "Profil: Mój"]:
		ok(find_button(title) == null, "poza główną listą: " + title)
	ok((find_button("Dev Tools") != null) == OS.is_debug_build(), "Dev Tools tylko w debug")
	if OS.is_debug_build():
		await press(find_button("Dev Tools"))
		ok(find_button("Poligon") != null and find_button("Profil: Mój") != null, "narzędzia w jednym panelu")
		await tap(KEY_ESCAPE)
		ok(find_button("Dev Tools").has_focus(), "powrót z Dev Tools")
	await press(find_button("Graj"))
	ok(find_button("Graj solo") != null and find_button("Kooperacja") != null, "oba tryby w Graj")
	await press(find_button("Kooperacja"))
	var menu := get_tree().current_scene
	ok(menu._ip.text == Settings.last_ip and menu._name.text == Settings.player_name, "dane połączenia")
	menu._ip.text = ""
	await press(find_button("Dołącz"))
	ok(not Net.online and _label("Podaj adres IP hosta."), "brak adresu bez próby połączenia")
	await tap(KEY_ESCAPE)
	ok(find_button("Kooperacja").has_focus(), "powrót do wyboru trybu")
	await press(find_button("Wróć"))
	ok(find_button("Graj").has_focus() and not _label("Sesja zakończona"), "powrót bez starego komunikatu")
	await tap(KEY_DOWN)
	ok(find_button("Progresja").has_focus(), "nawigacja klawiaturą")
	await tap(KEY_ENTER)
	await press(find_button("Drzewko progresji"))
	ok(find_button("Graj") == null and find_button("Maestrie") == null, "osobny ekran drzewka")
	await tap(KEY_ESCAPE)
	ok(find_button("Drzewko progresji").has_focus(), "powrót z drzewka")
	await press(find_button("Maestrie"))
	await tap(KEY_ESCAPE)
	ok(find_button("Maestrie").has_focus(), "powrót z maestrii")
	await tap(KEY_ESCAPE)
	await press(find_button("Kronika"))
	ok(_label("Tu pojawią się zakończone podejścia."), "pusta kronika")
	await tap(KEY_ESCAPE)
	for i in 6:
		Settings.profile.runs.append({"nights": 3, "kills": 14, "cls": "archer", "party": 2, "date": "2026-10-11"})
	Settings.profile.runs.append({"nights": 1, "kills": 2, "date": "2025-01-08"})
	var saved := Settings.profile.duplicate(true)
	await press(find_button("Kronika"))
	ok(_label("Łucznik") and _label("2026-10-11") and not _label("2025-01-08"), "pierwsza strona kroniki")
	await press(find_button("Starsze"))
	ok(_label("2025-01-08") and _label("—") and find_button("Starsze").disabled, "starszy zapis bez klasy")
	await press(find_button("Nowsze"))
	ok(_label("2026-10-11") and find_button("Nowsze").disabled, "powrót do najnowszych")
	await press(find_button("Wróć"))
	await press(find_button("Ustawienia"))
	ok(menu.find_children("*", "HSlider", true, false).size() == 5 and _label("Pełny ekran"), "wszystkie ustawienia")
	await tap(KEY_ESCAPE)
	ok(find_button("Ustawienia").has_focus(), "powrót z ustawień")
	ok(Settings.profile == saved, "menu nie zmienia historii ani postępu")
	Settings.profile = real_profile
	print("RESULT %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails else 0)
