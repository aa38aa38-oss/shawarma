extends Node
## 第二包素材 (extra.pck)：第一段用不到的圖和音樂，開遊戲後在背景下載，讓開機快一點。
## 在編輯器 / 原生版裡這些檔案本來就在，直接算準備好。

const PROBE := "res://assets/ending/ending_1.png"
const SAVE := "user://extra.pck"

var m                       # main.gd
var ready_ok := false
var req: HTTPRequest
var retry_t := 0.0
var queue: Array = []       # 下載好之後分好幾幀慢慢載入，才不會頓一下
var gap := 0


func setup(main) -> void:
	m = main
	if ResourceLoader.exists(PROBE) or not OS.has_feature("web"):
		_mounted()
		return
	req = HTTPRequest.new()
	req.accept_gzip = false        # 瀏覽器自己會解壓
	req.download_file = SAVE
	add_child(req)
	req.request_completed.connect(_done)
	_request()


func _request() -> void:
	var url = JavaScriptBridge.eval("new URL(window.__extraUrl || 'extra.pck', window.location.href).href", true)
	if req.request(String(url)) != OK:
		retry_t = 4.0


func _done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200 and ProjectSettings.load_resource_pack(SAVE, false):
		_mounted()
	else:
		retry_t = 4.0


func _mounted() -> void:
	ready_ok = true
	queue = ["bg/plaza", "bg/space", "mob/earthcore"]
	for lm in m.EarthScript.LANDMARKS:
		queue.append("landmarks/" + String(lm[0]))
	for i in m.ENDING.size():
		queue.append("ending/ending_%d" % (i + 1))
	for n in queue:
		m.tex_cache.erase(n)
	m.load_extra_audio()


func _process(delta: float) -> void:
	if retry_t > 0.0:
		retry_t -= delta
		if retry_t <= 0.0:
			_request()
	if not ready_ok or queue.is_empty():
		return
	gap -= 1
	if gap > 0:
		return
	gap = 6 if m.state == "play" else 1
	var n: String = queue.pop_front()
	var tx: Texture2D = m.tex_opt(n)
	if n.begins_with("ending/"):
		m.ending_imgs[int(n.get_slice("_", 1)) - 1] = tx
