extends Node

signal auth_result(success: bool, message: String, user_id: String, email: String)

const SUPABASE_URL := "https://snvvrwkzlqoludyvqyba.supabase.co"
const SUPABASE_PUBLISHABLE_KEY := "sb_publishable_bWTZ5LHn3PMMPHuGn9s81w_-p6BUyHY"

var access_token := ""
var current_user_id := ""
var current_email := ""
var _http: HTTPRequest
var _pending_action := ""

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 25.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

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
	_pending_action = "logout"
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: " + SUPABASE_PUBLISHABLE_KEY,
		"Authorization: Bearer " + access_token
	])
	var error := _http.request(SUPABASE_URL + "/auth/v1/logout", headers, HTTPClient.METHOD_POST, "{}")
	if error != OK:
		_pending_action = ""
		_emit_error("Logout request start nahi ho paya.")

func _valid_credentials(email: String, password: String) -> bool:
	return email.contains("@") and email.contains(".") and password.length() >= 8

func _send(endpoint: String, payload: Dictionary, action: String) -> void:
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_emit_error("Please wait, previous request abhi complete nahi hui.")
		return
	_pending_action = action
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: " + SUPABASE_PUBLISHABLE_KEY
	])
	var error := _http.request(SUPABASE_URL + endpoint, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if error != OK:
		_pending_action = ""
		_emit_error("Network request start nahi ho paya. Internet check karo.")

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var action := _pending_action
	_pending_action = ""
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	var data: Dictionary = parsed if parsed is Dictionary else {}
	if result != HTTPRequest.RESULT_SUCCESS:
		_emit_error("Network error. Internet connection check karke retry karo.")
		return
	if response_code < 200 or response_code >= 300:
		var detail := str(data.get("msg", data.get("message", data.get("error_description", data.get("error", "Request failed")))))
		_emit_error(detail)
		return
	match action:
		"signup":
			var user_data: Dictionary = data.get("user", {}) if data.get("user", {}) is Dictionary else {}
			var new_id := str(user_data.get("id", ""))
			var new_email := str(user_data.get("email", ""))
			if data.has("access_token"):
				_set_session(data, user_data)
				auth_result.emit(true, "Account created and logged in.", current_user_id, current_email)
			else:
				auth_result.emit(true, "Registration submitted. Email confirmation required ho sakta hai; inbox check karo, phir login karo.", new_id, new_email)
		"login":
			var user_data: Dictionary = data.get("user", {}) if data.get("user", {}) is Dictionary else {}
			_set_session(data, user_data)
			auth_result.emit(true, "Login successful.", current_user_id, current_email)
		"logout":
			_clear_session()
			auth_result.emit(true, "Logged out successfully.", "", "")

func _set_session(data: Dictionary, user_data: Dictionary) -> void:
	access_token = str(data.get("access_token", ""))
	current_user_id = str(user_data.get("id", ""))
	current_email = str(user_data.get("email", ""))

func _clear_session() -> void:
	access_token = ""
	current_user_id = ""
	current_email = ""

func _emit_error(message: String) -> void:
	auth_result.emit(false, message, current_user_id, current_email)
