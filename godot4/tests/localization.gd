extends SceneTree

const UI = preload("res://client_ui.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	var file := FileAccess.open("res://localization/ui.csv", FileAccess.READ)
	var header := file.get_csv_line()
	var rows: Array = []
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == header.size():
			rows.append(row)
	for locale in ["en", "ja", "zh_CN", "ko", "vi", "fr_FR"]:
		TranslationServer.set_locale(locale)
		var column := header.find(locale)
		if column < 0:
			column = 1
		for row in rows:
			check(tr(row[0]) == row[column], "%s missing translation: %s" % [locale, row[0]])
		var ui := UI.new()
		root.add_child(ui)
		ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.content_scale_size = Vector2i(390, 390)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		for viewport_size in [Vector2i(390, 844), Vector2i(844, 390)]:
			root.size = viewport_size
			for _frame in range(5):
				await process_frame
			check(ui._safe_margin.size.x <= ui.size.x, "%s width overflow %s" % [locale, viewport_size])
			check(ui.screen.get_global_rect().end.y <= ui.size.y, "%s height overflow %s" % [locale, viewport_size])
		check(ui.connect_button.text == tr("Connect"), "connect text")
		var privacy_page: String = {"en": "privacy-en.html", "ja": "privacy.html", "zh_CN": "privacy-zh-Hans.html", "ko": "privacy-ko.html", "vi": "privacy-vi.html"}.get(locale, "privacy-en.html")
		check(ui._privacy_url().ends_with(privacy_page), "privacy page language")
		check(preload("res://license_notices.gd").full_text().begins_with(tr("Tested with Godot 4.7.2 and 4.8. Other Godot 4.x versions have not been verified.")), "about translation")
		ui.host.text = ""
		ui._connect_pressed()
		check(ui.status.text == tr("Enter the Mac/PC IP address or hostname first."), "validation text")
		ui.client.disconnected.emit("Protocol version mismatch")
		check(ui.status.text == tr("Protocol version mismatch"), "disconnect text")
		ui.discovery.status_changed.emit("Select a game, then press Connect.")
		check(ui.discovery_status.text == tr("Select a game, then press Connect."), "discovery text")
		ui.queue_free()
		await process_frame
	print("Localization tests: failures %d" % failures)
	quit(failures)
