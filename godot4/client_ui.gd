extends Control

const RemoteClient = preload("res://addons/godot_remote/client.gd")
const Discovery = preload("res://addons/godot_remote/discovery.gd")
const LAN_PERMISSION := "android.permission.ACCESS_LOCAL_NETWORK"
var _waiting_for_lan_permission := false
var discovery := Discovery.new()
var server_picker := OptionButton.new()
var discovery_status := Label.new()
var _discovered: Array = []
var client := RemoteClient.new()
var screen := TextureRect.new()
var status := Label.new()
var host := LineEdit.new()
var port := SpinBox.new()
var password := LineEdit.new()
var _paste_target: LineEdit
var connect_button := Button.new()
var _active_pointers := {}
var _active_keys := {}
var _window_geometry := {}
var _last_layout := Rect2()
var _last_viewport_size := Vector2.ZERO
var _form_rows: Array[BoxContainer] = []
var _field_rows: Array[BoxContainer] = []
var _safe_margin := MarginContainer.new()
var _settings_scroll := ScrollContainer.new()
var _settings_column := VBoxContainer.new()
var settings_button := Button.new()
var _settings_controls: Array[Control] = []
var license_panel := PanelContainer.new()
var _license_margin := MarginContainer.new()

func _ready() -> void:
	if _needs_lan_permission():
		get_tree().on_request_permissions_result.connect(_on_lan_permission_result)
	# Godot selects the device locale; unsupported languages use English.
	var ui_theme := Theme.new()
	var ui_font := SystemFont.new()
	ui_font.font_names = PackedStringArray(["Noto Sans", "Noto Sans CJK JP", "Hiragino Sans", "PingFang SC", "Apple SD Gothic Neo"])
	ui_font.allow_system_fallback = true
	ui_theme.default_font = ui_font
	theme = ui_theme
	add_child(client)
	DisplayServer.screen_set_keep_on(true)
	if OS.has_feature("mobile"):
		get_window().content_scale_size = Vector2i(390, 390)
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	add_child(_safe_margin)
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	_safe_margin.add_child(layout)
	get_viewport().size_changed.connect(_viewport_resized)
	_update_safe_area.call_deferred()
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_settings_scroll.follow_focus = true
	layout.add_child(_settings_scroll)
	_settings_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.add_child(_settings_column)
	_settings_column.minimum_size_changed.connect(_update_safe_area.call_deferred)
	server_picker.custom_minimum_size.y = 48
	server_picker.fit_to_longest_item = false
	server_picker.clip_text = true
	server_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	server_picker.add_item(tr("Find a running game…"))
	server_picker.disabled = true
	server_picker.item_selected.connect(_server_selected)
	server_picker.get_popup().about_to_popup.connect(_fit_server_popup)
	_settings_column.add_child(server_picker)
	discovery_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_column.add_child(discovery_status)
	discovery.servers_changed.connect(_servers_changed)
	discovery.status_changed.connect(func(message): discovery_status.text = tr(message))
	discovery.window_geometry_changed.connect(_window_geometry_changed)
	add_child(discovery)
	var toolbar := VBoxContainer.new()
	_settings_column.add_child(toolbar)
	var host_row := BoxContainer.new()
	_form_rows.append(host_row)
	toolbar.add_child(host_row)
	var host_label := Label.new()
	host_label.text = tr("Host")
	host_label.custom_minimum_size.x = 92
	host_row.add_child(host_label)
	host.placeholder_text = tr("PC IP or hostname")
	host.clear_button_enabled = true
	host.text = "" if OS.has_feature("mobile") else "127.0.0.1"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.focus_entered.connect(func(): _paste_target = host)
	var host_field := BoxContainer.new()
	host_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field_rows.append(host_field)
	host_row.add_child(host_field)
	host_field.add_child(host)
	var host_paste_button := Button.new()
	host_paste_button.text = tr("Paste")
	host_paste_button.pressed.connect(func(): _paste_into_field(host))
	host_field.add_child(host_paste_button)
	var port_row := BoxContainer.new()
	_form_rows.append(port_row)
	toolbar.add_child(port_row)
	var port_label := Label.new()
	port_label.text = tr("Port")
	port_label.custom_minimum_size.x = 92
	port_row.add_child(port_label)
	port.min_value = 1
	port.max_value = 65535
	port.value = 22766
	port.custom_minimum_size.x = 110
	port.get_line_edit().virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	port_row.add_child(port)
	var password_row := BoxContainer.new()
	_form_rows.append(password_row)
	toolbar.add_child(password_row)
	var password_label := Label.new()
	password_label.text = tr("Password")
	password_label.custom_minimum_size.x = 92
	password_row.add_child(password_label)
	password.placeholder_text = tr("Password")
	password.clear_button_enabled = true
	password.secret = true
	password.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	password.focus_entered.connect(func(): _paste_target = password)
	var password_field := BoxContainer.new()
	password_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field_rows.append(password_field)
	password_row.add_child(password_field)
	password_field.add_child(password)
	var password_actions := HBoxContainer.new()
	password_field.add_child(password_actions)
	var password_visibility_button := Button.new()
	var eye_icon: Texture2D = load("res://eye.svg")
	var eye_off_icon: Texture2D = load("res://eye_off.svg")
	password_visibility_button.icon = eye_icon
	password_visibility_button.custom_minimum_size.x = 52
	password_visibility_button.tooltip_text = tr("Show or hide password")
	password_visibility_button.pressed.connect(func():
		password.secret = not password.secret
		password_visibility_button.icon = eye_icon if password.secret else eye_off_icon
	)
	password_actions.add_child(password_visibility_button)
	var password_paste_button := Button.new()
	password_paste_button.text = tr("Paste")
	password_paste_button.pressed.connect(func(): _paste_into_field(password))
	password_actions.add_child(password_paste_button)
	var action_row := HBoxContainer.new()
	toolbar.add_child(action_row)
	connect_button.text = tr("Connect")
	connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect_button.icon = load("res://connect.svg")
	connect_button.modulate = Color("#86e6ad")
	connect_button.pressed.connect(_connect_pressed)
	action_row.add_child(connect_button)
	var disconnect_button := Button.new()
	disconnect_button.text = tr("Disconnect")
	disconnect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	disconnect_button.icon = load("res://disconnect.svg")
	disconnect_button.modulate = Color("#f28b8b")
	disconnect_button.hide()
	disconnect_button.pressed.connect(func(): client.disconnect_from_host())
	action_row.add_child(disconnect_button)
	var licenses_button := Button.new()
	licenses_button.text = tr("About")
	licenses_button.tooltip_text = tr("App information and licenses")
	licenses_button.flat = true
	licenses_button.add_theme_font_size_override("font_size", 14)
	licenses_button.custom_minimum_size = Vector2(64, 44)
	licenses_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	licenses_button.pressed.connect(func(): license_panel.show(); get_viewport().gui_release_focus())
	status.text = tr("Enter the Mac/PC address on the same local network.")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_column.add_child(status)
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(screen)
	_settings_column.add_child(licenses_button)
	_settings_controls.assign([server_picker, discovery_status, toolbar, status, licenses_button])
	settings_button.text = tr("Settings")
	settings_button.custom_minimum_size = Vector2(96, 48)
	settings_button.size = Vector2(96, 48)
	settings_button.focus_mode = Control.FOCUS_NONE
	settings_button.hide()
	settings_button.pressed.connect(func(): _show_settings(not server_picker.visible))
	add_child(settings_button)
	for control in [host, host_paste_button, port, password, password_visibility_button, password_paste_button, connect_button, disconnect_button]:
		control.custom_minimum_size.y = 48
	var saved := ConfigFile.new()
	if saved.load("user://connection.cfg") == OK:
		host.text = saved.get_value("connection", "host", host.text)
		port.value = saved.get_value("connection", "port", port.value)
	client.connected.connect(func():
		status.text = tr("Connected — waiting for video")
		connect_button.hide()
		disconnect_button.show()
		_show_settings(false)
	)
	client.disconnected.connect(func(reason):
		status.text = tr(reason)
		screen.texture = null
		_active_pointers.clear()
		_active_keys.clear()
		disconnect_button.hide()
		connect_button.show()
		connect_button.disabled = false
		_show_settings(true)
	)
	client.frame_received.connect(_frame_received)
	_build_license_panel()

func _build_license_panel() -> void:
	add_child(license_panel)
	license_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("101d32")
	license_panel.add_theme_stylebox_override("panel", background)
	license_panel.add_child(_license_margin)
	for edge in ["left", "right", "top", "bottom"]:
		_license_margin.add_theme_constant_override("margin_" + edge, 24)
	var column := VBoxContainer.new()
	_license_margin.add_child(column)
	var heading := Label.new()
	heading.text = ProjectSettings.get_setting("application/config/name")
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(heading)
	var notices := RichTextLabel.new()
	notices.bbcode_enabled = false
	notices.selection_enabled = true
	notices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notices.text = preload("res://license_notices.gd").full_text()
	column.add_child(notices)
	var privacy := Button.new()
	privacy.text = tr("Privacy Policy")
	privacy.custom_minimum_size.y = 48
	privacy.pressed.connect(func(): OS.shell_open(_privacy_url()))
	column.add_child(privacy)
	var close := Button.new()
	close.text = tr("Close")
	close.custom_minimum_size.y = 48
	close.pressed.connect(func(): license_panel.hide(); get_viewport().gui_release_focus())
	column.add_child(close)
	license_panel.hide()


func _show_settings(show_panel: bool) -> void:
	_release_remote_input()
	for control in _settings_controls:
		control.visible = show_panel
	_settings_scroll.visible = show_panel
	_update_safe_area()
	settings_button.visible = client.authenticated
	settings_button.text = tr("Hide") if show_panel else tr("Settings")
	get_viewport().gui_release_focus()
	DisplayServer.virtual_keyboard_hide()

func _needs_lan_permission() -> bool:
	if OS.get_name() != "Android":
		return false
	var version = JavaClassWrapper.wrap("android.os.Build$VERSION")
	return version != null and int(version.SDK_INT) >= 37

func _request_lan_permission() -> bool:
	return OS.request_permission(LAN_PERMISSION)

func _on_lan_permission_result(permission: String, granted: bool) -> void:
	if permission != LAN_PERMISSION or not _waiting_for_lan_permission:
		return
	_waiting_for_lan_permission = false
	if granted:
		# Revalidate the current address in case it changed during the prompt.
		_connect_pressed()
	else:
		status.text = tr("To connect to your Mac/PC, allow Nearby devices in Android Settings → Apps → SHINRIYO Remote for Godot 4 → Permissions.")
		connect_button.disabled = false

func _connect_pressed() -> void:
	if _waiting_for_lan_permission:
		return
	if "://" in host.text:
		status.text = tr("Use your Mac/PC local IP address, not a web URL.")
		return
	if host.text.strip_edges().is_empty():
		status.text = tr("Enter the Mac/PC IP address or hostname first.")
		return
	if _needs_lan_permission():
		_waiting_for_lan_permission = true
		if not _request_lan_permission():
			status.text = tr("Allow local network access to connect.")
			return
		_waiting_for_lan_permission = false
	_connect_with_current_address()

func _connect_with_current_address() -> void:
	var saved := ConfigFile.new()
	saved.set_value("connection", "host", host.text.strip_edges())
	saved.set_value("connection", "port", int(port.value))
	saved.save("user://connection.cfg")
	var error := client.connect_to_host(host.text.strip_edges(), int(port.value), password.text)
	status.text = tr("Connecting…") if error == OK else tr("Connection failed: %s") % error_string(error)
	connect_button.disabled = error == OK
	get_viewport().gui_release_focus()
	DisplayServer.virtual_keyboard_hide()

func _paste_into_field(field: LineEdit) -> void:
	var clipboard := DisplayServer.clipboard_get()
	if clipboard.is_empty():
		status.text = tr("Clipboard is empty.")
		return
	field.text = clipboard
	field.caret_column = field.text.length()
	_paste_target = field
	status.text = tr("Pasted.")

func _frame_received(image: Image) -> void:
	if screen.texture is ImageTexture and screen.texture.get_size() == Vector2(image.get_size()):
		screen.texture.update(image)
	else:
		screen.texture = ImageTexture.create_from_image(image)
	status.text = tr("Connected — %d × %d") % [image.get_width(), image.get_height()]

func _image_rect() -> Rect2:
	if not screen.texture or screen.size.x <= 0 or screen.size.y <= 0:
		return Rect2()
	var image_size := screen.texture.get_size()
	var factor := minf(screen.size.x / image_size.x, screen.size.y / image_size.y)
	var shown := image_size * factor
	return Rect2(screen.global_position + (screen.size - shown) * 0.5, shown)

func _input(event: InputEvent) -> void:
	# GUI buttons need emulated mouse events on mobile; do not forward them
	# alongside the original touch event to the remote game.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if license_panel.visible or not client.authenticated or not screen.texture:
		return
	var rect := _image_rect()
	if not rect.has_area():
		return
	var pointer := ""
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer = "touch:%s" % event.index
	elif event is InputEventMouseButton:
		pointer = "mouse:%s" % event.button_index
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			if (settings_button.visible and settings_button.get_global_rect().has_point(event.position)) or not rect.has_point(event.position):
				return
			if client.send_input(event, rect) != OK:
				return
			_remember_pointer(pointer, event, rect)
			get_viewport().set_input_as_handled()
			return
		elif not _active_pointers.has(pointer):
			return
		else:
			_active_pointers.erase(pointer)
	elif event is InputEventScreenDrag:
		if not _active_pointers.has(pointer):
			return
		_remember_pointer(pointer, event, rect)
	elif event is InputEventMouseMotion:
		if _active_pointers.is_empty() and ((settings_button.visible and settings_button.get_global_rect().has_point(event.position)) or not rect.has_point(event.position)):
			return
		if _active_pointers.is_empty() and event.button_mask != 0:
			return
		for key in _active_pointers:
			if key.begins_with("mouse:"):
				_remember_pointer(key, event, rect)
	elif event is InputEventKey:
		var key := "%s:%s" % [event.keycode, event.physical_keycode]
		if event.pressed and get_viewport().gui_get_focus_owner() != null:
			return
		if event.pressed:
			_active_keys[key] = event.duplicate()
		elif not _active_keys.has(key):
			return
		else:
			_active_keys.erase(key)
	else:
		return
	client.send_input(event, rect)
	get_viewport().set_input_as_handled()

func _remember_pointer(pointer: String, event: InputEvent, rect: Rect2) -> void:
	if not rect.has_area():
		return
	var release: InputEvent
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		release = _active_pointers[pointer]
	else:
		release = event.duplicate()
	release.position = ((event.position - rect.position) / rect.size).clamp(Vector2.ZERO, Vector2.ONE)
	_active_pointers[pointer] = release

func _release_remote_input() -> void:
	# Release at the previous normalized position, even if the viewport has
	# already changed or the new stream rectangle hasn't been laid out yet.
	for event in _active_pointers.values() + _active_keys.values():
		event.pressed = false
		client.send_input(event, Rect2(Vector2.ZERO, Vector2.ONE))
	_active_pointers.clear()
	_active_keys.clear()

func _viewport_resized() -> void:
	_release_remote_input()
	_update_safe_area.call_deferred()
	_refresh_server_labels.call_deferred()

func _window_geometry_changed(geometry: Dictionary) -> void:
	_window_geometry = geometry
	_update_safe_area()

func _process(_delta: float) -> void:
	# Native safe areas may change without a viewport resize (fold or camera).
	if OS.has_feature("mobile"):
		_update_safe_area()

func _update_safe_area() -> void:
	# The native bridge provides the current window size in UIKit points. Keep
	# 48pt controls usable on both displays instead of magnifying them when the
	# device unfolds. The original scale remains the fallback for older builds.
	var native_size := _matching_native_size(size, _window_geometry)
	if OS.has_feature("ios") and native_size != Vector2.ZERO:
		var point_size := Vector2i(native_size.round())
		if get_window().content_scale_size != point_size:
			get_window().content_scale_size = point_size
	var insets := Vector4.ZERO
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var window_size := Vector2(DisplayServer.window_get_size())
		insets = safe_area_insets(safe, window_size, size)
	var usable := Rect2(Vector2(insets.x, insets.y), size - Vector2(insets.x + insets.z, insets.y + insets.w))
	usable = usable_window_rect(size, usable, _window_geometry)
	if usable != _last_layout or size != _last_viewport_size:
		_release_remote_input()
		_last_layout = usable
		_last_viewport_size = size
		# PopupWindow coordinates are independent of the content pane.
		# Close an open picker before moving it to the new display/pane.
		server_picker.get_popup().hide()
		_refresh_server_labels()
		var form_width := usable.size.x - 32
		for row in _form_rows:
			row.vertical = form_width < 340
		for row in _field_rows:
			row.vertical = form_width < 230
	insets = Vector4(usable.position.x, usable.position.y, size.x - usable.end.x, size.y - usable.end.y)
	var license_padding := 12 if usable.size.x < 340 else 24
	_set_margins(_license_margin, insets, license_padding, license_padding)
	var padding := 8 if server_picker.visible else 0
	var top_padding := 60 if server_picker.visible and client.authenticated else padding
	_set_margins(_safe_margin, insets, padding, top_padding)
	var available_height := maxf(0, usable.size.y - top_padding - padding - 8)
	var settings_height := minf(_settings_column.get_combined_minimum_size().y, available_height)
	if _settings_scroll.custom_minimum_size.y != settings_height:
		_settings_scroll.custom_minimum_size.y = settings_height

	settings_button.position = Vector2(usable.end.x - settings_button.size.x - 8, usable.position.y + 8)

func _set_margins(container: MarginContainer, insets: Vector4, padding: int, top_padding: int) -> void:
	var values := [int(ceil(insets.x)) + padding, int(ceil(insets.y)) + top_padding,
		int(ceil(insets.z)) + padding, int(ceil(insets.w)) + padding]
	var edges := ["margin_left", "margin_top", "margin_right", "margin_bottom"]
	for index in edges.size():
		if container.get_theme_constant(edges[index]) != values[index]:
			container.add_theme_constant_override(edges[index], values[index])

static func usable_window_rect(logical_size: Vector2, fallback: Rect2, geometry: Dictionary) -> Rect2:
	if _matching_native_size(logical_size, geometry) == Vector2.ZERO:
		return fallback
	var safe := _normalized_rect(geometry.get("safe"), logical_size)
	if not safe.has_area():
		return fallback
	return _largest_usable_pane(safe, logical_size, geometry.get("reserved", []))

static func _matching_native_size(logical_size: Vector2, geometry: Dictionary) -> Vector2:
	var native_size: Variant = geometry.get("size")
	if not native_size is Array or native_size.size() != 2:
		return Vector2.ZERO
	for value in native_size:
		if not (value is float or value is int) or not is_finite(float(value)) or value <= 0:
			return Vector2.ZERO
	if logical_size.x <= 0 or logical_size.y <= 0:
		return Vector2.ZERO
	# Ignore a snapshot from the previous display while the OS is resizing.
	if absf((float(native_size[0]) / float(native_size[1])) / (logical_size.x / logical_size.y) - 1.0) > 0.03:
		return Vector2.ZERO
	return Vector2(native_size[0], native_size[1])

static func _largest_usable_pane(safe: Rect2, logical_size: Vector2, reserved: Variant) -> Rect2:
	var panes: Array[Rect2] = [safe]
	if reserved is Array:
		for raw in reserved.slice(0, 8):
			var region := _normalized_rect(raw, logical_size)
			if not region.has_area():
				continue
			region = region.grow(1.0)
			var next: Array[Rect2] = []
			for pane in panes:
				var cut := pane.intersection(region)
				if not cut.has_area():
					next.append(pane)
					continue
				# The usable areas on each side of any hinge or occlusion.
				for part in [
					Rect2(pane.position, Vector2(cut.position.x - pane.position.x, pane.size.y)),
					Rect2(Vector2(cut.end.x, pane.position.y), Vector2(pane.end.x - cut.end.x, pane.size.y)),
					Rect2(pane.position, Vector2(pane.size.x, cut.position.y - pane.position.y)),
					Rect2(Vector2(pane.position.x, cut.end.y), Vector2(pane.size.x, pane.end.y - cut.end.y))]:
					if part.has_area():
						next.append(part)
			panes = next
	var largest := Rect2()
	for pane in panes:
		if pane.get_area() > largest.get_area():
			largest = pane
	return largest if largest.has_area() else safe

static func _normalized_rect(raw: Variant, logical_size: Vector2) -> Rect2:
	if not raw is Array or raw.size() != 4:
		return Rect2()
	for value in raw:
		if not (value is float or value is int) or not is_finite(float(value)):
			return Rect2()
	return Rect2(Vector2(raw[0], raw[1]) * logical_size, Vector2(raw[2], raw[3]) * logical_size).intersection(Rect2(Vector2.ZERO, logical_size))

static func safe_area_insets(safe: Rect2, window_size: Vector2, logical_size: Vector2) -> Vector4:
	if window_size.x <= 0 or window_size.y <= 0 or not safe.has_area():
		return Vector4.ZERO
	var ratio := logical_size / window_size
	return Vector4(maxf(0, safe.position.x) * ratio.x, maxf(0, safe.position.y) * ratio.y,
		maxf(0, window_size.x - safe.end.x) * ratio.x, maxf(0, window_size.y - safe.end.y) * ratio.y)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_release_remote_input()
		client.disconnect_from_host("Disconnected while app is in background")

func _servers_changed(servers: Array) -> void:
	var selected_id := ""
	if server_picker.selected > 0 and server_picker.selected <= _discovered.size():
		selected_id = _discovered[server_picker.selected - 1].id
	_discovered = servers
	server_picker.clear()
	server_picker.add_item(tr("Select a running game…"))
	for entry in servers:
		server_picker.add_item(_server_label(entry))
		server_picker.set_item_tooltip(server_picker.item_count - 1, "%s:%d" % [entry.host, entry.port])
		if entry.id == selected_id:
			server_picker.select(server_picker.item_count - 1)
	server_picker.disabled = servers.is_empty()

func _server_selected(index: int) -> void:
	if index <= 0 or index > _discovered.size():
		return
	var entry: Dictionary = _discovered[index - 1]
	host.text = entry.host
	port.value = entry.port
	get_viewport().gui_release_focus()

func _server_label(entry: Dictionary) -> String:
	var label: String = entry.name
	var font := server_picker.get_theme_font("font")
	var font_size := server_picker.get_theme_font_size("font_size")
	var max_width := maxf(40.0, _last_layout.size.x - 100.0)
	if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
		return label
	while label.length() > 1 and font.get_string_size(label + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
		label = label.left(label.length() - 1)
	return label + "…"

func _refresh_server_labels() -> void:
	for index in _discovered.size():
		server_picker.set_item_text(index + 1, _server_label(_discovered[index]))

func _fit_server_popup() -> void:
	_refresh_server_labels()
	# iOS uses embedded popup windows. Limit the list to the current pane so
	# selecting a server never requires touching across the active hinge.
	if get_viewport().gui_embed_subwindows and _last_layout.has_area():
		var popup := server_picker.get_popup()
		popup.max_size = Vector2i(_last_layout.size.floor())
		_clamp_server_popup.call_deferred()

func _clamp_server_popup() -> void:
	var popup := server_picker.get_popup()
	if popup.visible:
		var minimum := Vector2i(_last_layout.position.ceil())
		var maximum := Vector2i(_last_layout.end.floor()) - popup.size
		popup.position = popup.position.clamp(minimum, maximum.max(minimum))

func _privacy_url() -> String:
	var language := TranslationServer.get_locale().get_slice("_", 0)
	var pages := {"ja": "privacy.html", "en": "privacy-en.html", "zh": "privacy-zh-Hans.html", "ko": "privacy-ko.html", "vi": "privacy-vi.html"}
	return "https://shinriyo-remote.netlify.app/" + pages.get(language, "privacy-en.html")
