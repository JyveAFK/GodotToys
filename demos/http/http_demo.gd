extends Control
## HTTP requests with the HTTPRequest node.
##
##   var nodHttp := HTTPRequest.new(); add_child(nodHttp)
##   nodHttp.request_completed.connect(_on_done)
##   nodHttp.request(strUrl, strHeaderArray, HTTPClient.METHOD_GET)
##   _on_done(intResult, intResponseCode, strHeaderArray, intBodyArray: PackedByteArray)
##
## Always check BOTH `result` (did the connection work? RESULT_SUCCESS) and
## `response_code` (did the server say 200?). Use one HTTPRequest per
## concurrent request - a node can only run one request at a time.
## For POSTing JSON: nodHttp.request(strUrl, ["Content-Type: application/json"],
##                                   HTTPClient.METHOD_POST, JSON.stringify(dicData))

const API_URL := "https://api.github.com/repos/godotengine/godot"
const IMAGE_URL := "https://raw.githubusercontent.com/godotengine/godot/master/icon.png"

var _nodHttp := HTTPRequest.new()
var _nodImageHttp := HTTPRequest.new()
var _nodOut := RichTextLabel.new()
var _nodImage := TextureRect.new()
var _nodUrl := LineEdit.new()


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.1, 0.11, 0.13)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)
	_nodHttp.timeout = 10.0
	_nodHttp.request_completed.connect(_on_json_completed)
	add_child(_nodHttp)
	_nodImageHttp.timeout = 15.0
	# download_file streams straight to disk instead of keeping the body in RAM.
	_nodImageHttp.download_file = "user://downloaded_icon.png"
	_nodImageHttp.request_completed.connect(_on_image_completed)
	add_child(_nodImageHttp)

	var nodVBoxContainer := VBoxContainer.new()
	nodVBoxContainer.position = Vector2(30, 80)
	nodVBoxContainer.custom_minimum_size = Vector2(900, 560)
	add_child(nodVBoxContainer)
	_nodUrl.text = API_URL
	nodVBoxContainer.add_child(_nodUrl)
	var nodRow := HBoxContainer.new()
	nodVBoxContainer.add_child(nodRow)
	var nodGetBtn := Button.new()
	nodGetBtn.text = "GET JSON"
	nodGetBtn.pressed.connect(_get_json)
	nodRow.add_child(nodGetBtn)
	var nodImgBtn := Button.new()
	nodImgBtn.text = "Download image to user://"
	nodImgBtn.pressed.connect(_download_image)
	nodRow.add_child(nodImgBtn)
	var nodBadBtn := Button.new()
	nodBadBtn.text = "Try a bad host (error handling)"
	nodBadBtn.pressed.connect(func() -> void:
		_nodUrl.text = "https://this-host-does-not-exist.invalid/"
		_get_json())
	nodRow.add_child(nodBadBtn)
	_nodOut.custom_minimum_size = Vector2(900, 380)
	_nodOut.bbcode_enabled = true
	_nodOut.selection_enabled = true
	nodVBoxContainer.add_child(_nodOut)
	_nodImage.custom_minimum_size = Vector2(128, 128)
	_nodImage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_nodImage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	nodVBoxContainer.add_child(_nodImage)
	DemoOverlay.set_help("Needs an internet connection. Shows success and failure paths.")


func _get_json() -> void:
	_nodOut.text = "Requesting %s ..." % _nodUrl.text
	# Many APIs (GitHub included) require a User-Agent header.
	var intErr := _nodHttp.request(_nodUrl.text, ["User-Agent: GodotReferenceProject", "Accept: application/json"])
	if intErr != OK:
		_nodOut.text = "[color=salmon]Couldn't start request: %s[/color]" % error_string(intErr)


func _on_json_completed(intResult: int, intCode: int, _strHeaderArray: PackedStringArray, intBodyArray: PackedByteArray) -> void:
	if intResult != HTTPRequest.RESULT_SUCCESS:
		_nodOut.text = "[color=salmon]Connection failed: result %d (%s)[/color]\nSee HTTPRequest.Result: CANT_RESOLVE, TIMEOUT, TLS_HANDSHAKE_ERROR..." % [intResult, _result_name(intResult)]
		return
	if intCode != 200:
		_nodOut.text = "[color=orange]Server answered HTTP %d[/color]\n%s" % [intCode, intBodyArray.get_string_from_utf8().left(500)]
		return
	var objData: Variant = JSON.parse_string(intBodyArray.get_string_from_utf8())
	if objData == null:
		_nodOut.text = "[color=orange]Response wasn't JSON[/color]"
		return
	if objData is Dictionary and objData.has("stargazers_count"):
		_nodOut.text = "[b]%s[/b]\n%s\nStars: %s   Forks: %s   Open issues: %s\nLanguage: %s   License: %s" % [
			objData.get("full_name"), objData.get("description"), objData.get("stargazers_count"),
			objData.get("forks_count"), objData.get("open_issues_count"), objData.get("language"),
			(objData.get("license", {}) as Dictionary).get("name", "?") if objData.get("license") is Dictionary else "?"]
	else:
		_nodOut.text = JSON.stringify(objData, "  ").left(3000)


func _download_image() -> void:
	_nodImageHttp.request(IMAGE_URL, ["User-Agent: GodotReferenceProject"])


func _on_image_completed(intResult: int, intCode: int, _strHeaderArray: PackedStringArray, _intBodyArray: PackedByteArray) -> void:
	if intResult != HTTPRequest.RESULT_SUCCESS or intCode != 200:
		_nodOut.text = "[color=salmon]Image download failed (result %s, HTTP %d)[/color]" % [_result_name(intResult), intCode]
		return
	var resImg := Image.load_from_file("user://downloaded_icon.png")
	if resImg:
		_nodImage.texture = ImageTexture.create_from_image(resImg)
		_nodOut.text = "Saved to %s" % ProjectSettings.globalize_path("user://downloaded_icon.png")


func _result_name(intResult: int) -> String:
	var dicNames := {
		HTTPRequest.RESULT_SUCCESS: "SUCCESS", HTTPRequest.RESULT_CANT_CONNECT: "CANT_CONNECT",
		HTTPRequest.RESULT_CANT_RESOLVE: "CANT_RESOLVE", HTTPRequest.RESULT_CONNECTION_ERROR: "CONNECTION_ERROR",
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: "TLS_HANDSHAKE_ERROR", HTTPRequest.RESULT_TIMEOUT: "TIMEOUT",
		HTTPRequest.RESULT_NO_RESPONSE: "NO_RESPONSE",
	}
	return dicNames.get(intResult, str(intResult))
