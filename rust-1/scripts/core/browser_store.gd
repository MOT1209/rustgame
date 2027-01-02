class_name BrowserStore
extends RefCounted
## A second place for the save in a browser. The files of the game reach the
## browser's disk a moment later, which is too late when the page is being
## closed; localStorage takes the text at once. Does nothing outside a browser.

static var _leaving: JavaScriptObject


static func put(key: String, text: String) -> void:
	_run("localStorage.setItem(%s, %s)" % [JSON.stringify(key), JSON.stringify(text)])


static func take(key: String) -> String:
	var text = _run("localStorage.getItem(%s)" % JSON.stringify(key))
	return text if text is String else ""


static func erase(key: String) -> void:
	_run("localStorage.removeItem(%s)" % JSON.stringify(key))


## A site may forbid storage or it may be full: then the files are all there is.
static func _run(script: String) -> Variant:
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.eval("(function(){try{return %s}catch(e){return null}})()" % script, true)


## Calls `action` when the page is closed, reloaded or put aside.
static func on_leaving(action: Callable) -> void:
	if OS.has_feature("web"):
		_leaving = JavaScriptBridge.create_callback(func(_event: Array) -> void: action.call())
		_listen(_leaving)


static func stop_listening() -> void:
	if OS.has_feature("web"):
		_listen(null)
		_leaving = null


static func _listen(callback: JavaScriptObject) -> void:
	JavaScriptBridge.get_interface("window").onpagehide = callback
	JavaScriptBridge.get_interface("document").onvisibilitychange = callback
