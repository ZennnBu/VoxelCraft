extends Node

signal auth_result(success: bool, message: String, user_id: String, email: String)
signal cloud_save_result(success: bool, message: String)
signal cloud_save_received(success: bool, message: String, save_data: Dictionary)

const SUPABASE_URL := "https://snvvrwkzlqoludyvqyba.supabase.co"
const SUPABASE_PUBLISHABLE_KEY := "sb_publishable_bWTZ5LHn3PMMPHuGn9s81w_-p6BUyHY"
const SESSION_FILE := "user://voxelcraft_session.cfg"
const WORLD_SAVE_FILE := "user://worlds/default_world.json"

var access_token := ""
var refresh_token := ""
var current_user_id := ""
var current_email := ""
var _http: HTTPRequest
var _pending_action := ""

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 30.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	_restore_session()

func is_logged_in() -> bool:
	return not access_token.is_empty() and not current_user_id.is_empty()

func sign_up(email: String, password: String) -> void:
	var clean_email := email.strip_edges().to_lower()
	if not _valid_credentials(clean_email, password):
		_emit_error("Valid email aur kam se kam 8-character password enter karo.")
		return
	_send("/auth/v1/signup", {"email": clean_email, "password": password}, "signup")

func sign_in(email: String, password: String) -> void:
	var clean_email := email.strip_edges().to_lower()
	if not _valid_credentials(clean_email, password):
		_emit_error("Valid email aur password enter karo.")
		return
	_send("/auth/v1/token?grant_type=password", {"email": clean_email, "password": password}, "login")

func sign_out() -> void:
	if not is_logged_in():
		_clear_session()
		auth_result.emit(true, "You are signed out.", "", "")
		return
	_send("/auth/v1/logout", {}, "logout", true)

func upload_cloud_save() -> void:
	if not is_logged_in():
		cloud_save_result.emit(false, "Cloud save ke liye pehle login karo.")
		return
	if not FileAccess.file_exists(WORLD_SAVE_FILE):
		cloud_save_result.emit(false, "Local world save nahi mila. Pehle world save karo.")
		return
	var file := FileAccess.open(WORLD_SAVE_FILE, FileAccess.READ)
	if file == null:
		cloud_save_result.emit(false, "Local save read nahi ho paya.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		cloud_save_result.emit(false, "Local world save invalid hai.")
		return
	var payload := {"user_id": current_user_id, "save_data": parsed, "updated_at": Time.get_datetime_string_from_system(true)}
	_send_rest("/rest/v1/player_saves?on_conflict=user_id", payload, "cloud_upload", HTTPClient.METHOD_POST, ["Prefer: resolution=merge-duplicates,return=minimal"])

func download_cloud_save() -> void:
	if not is_logged_in():
		cloud_save_received.emit(false, "Cloud save ke liye pehle login karo.", {})
		return
	var url := SUPABASE_URL + "/rest/v1/player_saves?select=save_data&user_id=eq." + current_user_id
	_send_raw(url, HTTPClient.METHOD_GET, "", "cloud_download", true, ["Accept: application/json", "apikey: " + SUPABASE_PUBLISHABLE_KEY, "Authorization: Bearer " + access_token])

func _valid_credentials(email: String, password: String) -> bool:
	return email.contains("@") and email.contains(".") and password.length() >= 8

func _send(endpoint: String, payload: Dictionary, action: String, authenticated: bool = false) -> void:
	var headers := ["Content-Type: application/json", "apikey: " + SUPABASE_PUBLISHABLE_KEY]
	if authenticated and not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	_send_raw(SUPABASE_URL + endpoint, HTTPClient.METHOD_POST, JSON.stringify(payload), action, false, headers)

func _send_rest(endpoint: String, payload: Dictionary, action: String, method: HTTPClient.Method, extra_headers: Array = []) -> void:
	var headers := ["Content-Type: application/json", "apikey: " + SUPABASE_PUBLISHABLE_KEY, "Authorization: Bearer " + access_token]
	for header in extra_headers:
		headers.append(str(header))
	_send_raw(SUPABASE_URL + endpoint, method, JSON.stringify(payload), action, false, headers)

func _send_raw(url: String, method: HTTPClient.Method, body: String, action: String, authenticated: bool, headers: Array) -> void:
	if _pending_action != "":
		_emit_error("Please wait, previous request abhi complete nahi hui.")
		return
	_pending_action = action
	var packed_headers := PackedStringArray()
	for header in headers:
		packed_headers.append(str(header))
	var error := _http.request(url, packed_headers, method, body)
	if error != OK:
		_pending_action = ""
		_emit_error("Network request start nahi ho paya. Internet check karo.")

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var action := _pending_action
	_pending_action = ""
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	var data: Variant = parsed
	var object_data: Dictionary = data if data is Dictionary else {}
	if result != HTTPRequest.RESULT_SUCCESS:
		_handle_failure(action, "Network error. Internet connection check karke retry karo.")
		return
	if response_code < 200 or response_code >= 300:
		var detail := str(object_data.get("msg", object_data.get("message", object_data.get("error_description", object_data.get("error", "Request failed")))))
		_handle_failure(action, detail)
		return
	match action:
		"signup":
			var user_data: Dictionary = object_data.get("user", {}) if object_data.get("user", {}) is Dictionary else {}
			if object_data.has("access_token"):
				_set_session(object_data, user_data)
				auth_result.emit(true, "Account created and logged in.", current_user_id, current_email)
			else:
				auth_result.emit(true, "Registration submitted. Email confirmation required ho sakta hai; inbox check karo, phir login karo.", str(user_data.get("id", "")), str(user_data.get("email", "")))
		"login", "refresh":
			var user_data: Dictionary = object_data.get("user", {}) if object_data.get("user", {}) is Dictionary else {}
			_set_session(object_data, user_data)
			auth_result.emit(true, "Login successful." if action == "login" else "Session restored.", current_user_id, current_email)
		"logout":
			_clear_session()
			auth_result.emit(true, "Logged out successfully.", "", "")
		"cloud_upload":
			cloud_save_result.emit(true, "Cloud save uploaded successfully.")
		"cloud_download":
			if data is Array and not data.is_empty() and data[0] is Dictionary and data[0].has("save_data"):
				var save_data: Variant = data[0]["save_data"]
				if save_data is Dictionary:
					var dir_error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://worlds"))
					if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
						cloud_save_received.emit(false, "Local save folder create nahi hua.", {})
					else:
						var save_file := FileAccess.open(WORLD_SAVE_FILE, FileAccess.WRITE)
						if save_file == null:
							cloud_save_received.emit(false, "Cloud save local storage mein write nahi hua.", {})
						else:
							save_file.store_string(JSON.stringify(save_data))
							save_file.close()
							cloud_save_received.emit(true, "Cloud save downloaded. Main menu se Load Saved World choose karo.", save_data)
				else:
					cloud_save_received.emit(false, "Cloud save data invalid hai.", {})
			else:
				cloud_save_received.emit(false, "Is account ke liye cloud save nahi mila.", {})

func _handle_failure(action: String, message: String) -> void:
	if action == "refresh":
		_clear_session()
		auth_result.emit(false, "Saved session expire ho gaya. Dobara login karo.", "", "")
	elif action == "cloud_upload":
		cloud_save_result.emit(false, message)
	elif action == "cloud_download":
		cloud_save_received.emit(false, message, {})
	else:
		_emit_error(message)

func _set_session(data: Dictionary, user_data: Dictionary) -> void:
	access_token = str(data.get("access_token", ""))
	refresh_token = str(data.get("refresh_token", ""))
	current_user_id = str(user_data.get("id", ""))
	current_email = str(user_data.get("email", ""))
	_save_session()

func _save_session() -> void:
	if refresh_token.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("auth", "refresh_token", refresh_token)
	config.save(SESSION_FILE)

func _restore_session() -> void:
	var config := ConfigFile.new()
	if config.load(SESSION_FILE) != OK:
		return
	refresh_token = str(config.get_value("auth", "refresh_token", ""))
	if refresh_token.is_empty():
		return
	_send("/auth/v1/token?grant_type=refresh_token", {"refresh_token": refresh_token}, "refresh")

func _clear_session() -> void:
	access_token = ""
	refresh_token = ""
	current_user_id = ""
	current_email = ""
	var config := ConfigFile.new()
	config.save(SESSION_FILE)

func _emit_error(message: String) -> void:
	auth_result.emit(false, message, current_user_id, current_email)
