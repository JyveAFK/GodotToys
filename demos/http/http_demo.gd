extends Control
## HTTP requests with the HTTPRequest node.
##
##   var http := HTTPRequest.new(); add_child(http)
##   http.request_completed.connect(_on_done)
##   http.request(url, headers, HTTPClient.METHOD_GET)
##   _on_done(result, response_code, headers, body: PackedByteArray)
##
## Always check BOTH `result` (did the connection work? RESULT_SUCCESS) and
## `response_code` (did the server say 200?). Use one HTTPRequest per
## concurrent request - a node can only run one request at a time.
## For POSTing JSON: http.request(url, ["Content-Type: application/json"],
##                                HTTPClient.METHOD_POST, JSON.stringify(data))

const API_URL := "https://api.github.com/repos/godotengine/godot"
const IMAGE_URL := "https://raw.githubusercontent.com/godotengine/godot/master/icon.png"

var _http := HTTPRequest.new()
var _image_http := HTTPRequest.new()
var _out := RichTextLabel.new()
var _image := TextureRect.new()
var _url := LineEdit.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.11, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_http.timeout = 10.0
	_http.request_completed.connect(_on_json_completed)
	add_child(_http)
	_image_http.timeout = 15.0
	# download_file streams straight to disk instead of keeping the body in RAM.
	_image_http.download_file = "user://downloaded_icon.png"
	_image_http.request_completed.connect(_on_image_completed)
	add_child(_image_http)

	var v := VBoxContainer.new()
	v.position = Vector2(30, 80)
	v.custom_minimum_size = Vector2(900, 560)
	add_child(v)
	_url.text = API_URL
	v.add_child(_url)
	var row := HBoxContainer.new()
	v.add_child(row)
	var get_btn := Button.new()
	get_btn.text = "GET JSON"
	get_btn.pressed.connect(_get_json)
	row.add_child(get_btn)
	var img_btn := Button.new()
	img_btn.text = "Download image to user://"
	img_btn.pressed.connect(_download_image)
	row.add_child(img_btn)
	var bad_btn := Button.new()
	bad_btn.text = "Try a bad host (error handling)"
	bad_btn.pressed.connect(func() -> void:
		_url.text = "https://this-host-does-not-exist.invalid/"
		_get_json())
	row.add_child(bad_btn)
	_out.custom_minimum_size = Vector2(900, 380)
	_out.bbcode_enabled = true
	_out.selection_enabled = true
	v.add_child(_out)
	_image.custom_minimum_size = Vector2(128, 128)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(_image)
	DemoOverlay.set_help("Needs an internet connection. Shows success and failure paths.")


func _get_json() -> void:
	_out.text = "Requesting %s ..." % _url.text
	# Many APIs (GitHub included) require a User-Agent header.
	var err := _http.request(_url.text, ["User-Agent: GodotReferenceProject", "Accept: application/json"])
	if err != OK:
		_out.text = "[color=salmon]Couldn't start request: %s[/color]" % error_string(err)


func _on_json_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_out.text = "[color=salmon]Connection failed: result %d (%s)[/color]\nSee HTTPRequest.Result: CANT_RESOLVE, TIMEOUT, TLS_HANDSHAKE_ERROR..." % [result, _result_name(result)]
		return
	if code != 200:
		_out.text = "[color=orange]Server answered HTTP %d[/color]\n%s" % [code, body.get_string_from_utf8().left(500)]
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if data == null:
		_out.text = "[color=orange]Response wasn't JSON[/color]"
		return
	if data is Dictionary and data.has("stargazers_count"):
		_out.text = "[b]%s[/b]\n%s\nStars: %s   Forks: %s   Open issues: %s\nLanguage: %s   License: %s" % [
			data.get("full_name"), data.get("description"), data.get("stargazers_count"),
			data.get("forks_count"), data.get("open_issues_count"), data.get("language"),
			(data.get("license", {}) as Dictionary).get("name", "?") if data.get("license") is Dictionary else "?"]
	else:
		_out.text = JSON.stringify(data, "  ").left(3000)


func _download_image() -> void:
	_image_http.request(IMAGE_URL, ["User-Agent: GodotReferenceProject"])


func _on_image_completed(result: int, code: int, _h: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_out.text = "[color=salmon]Image download failed (result %s, HTTP %d)[/color]" % [_result_name(result), code]
		return
	var img := Image.load_from_file("user://downloaded_icon.png")
	if img:
		_image.texture = ImageTexture.create_from_image(img)
		_out.text = "Saved to %s" % ProjectSettings.globalize_path("user://downloaded_icon.png")


func _result_name(result: int) -> String:
	var names := {
		HTTPRequest.RESULT_SUCCESS: "SUCCESS", HTTPRequest.RESULT_CANT_CONNECT: "CANT_CONNECT",
		HTTPRequest.RESULT_CANT_RESOLVE: "CANT_RESOLVE", HTTPRequest.RESULT_CONNECTION_ERROR: "CONNECTION_ERROR",
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: "TLS_HANDSHAKE_ERROR", HTTPRequest.RESULT_TIMEOUT: "TIMEOUT",
		HTTPRequest.RESULT_NO_RESPONSE: "NO_RESPONSE",
	}
	return names.get(result, str(result))
