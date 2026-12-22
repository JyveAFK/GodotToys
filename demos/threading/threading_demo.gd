extends Control
## Multithreading, two patterns.
##
## A) WorkerThreadPool.add_group_task(): split one big job (a Mandelbrot image)
##    into N independent pieces (rows) that run on all CPU cores. The main
##    thread polls progress and stays responsive.
##
## B) A long-lived Thread with a job queue: Mutex protects the shared queue,
##    Semaphore wakes the worker when work arrives, results come back to the
##    main thread with call_deferred() (never touch nodes from a thread!).
##
## Rules of thumb:
##   * Don't modify the scene tree or most nodes from other threads.
##   * Guard any data shared between threads with a Mutex.
##   * Always join threads (wait_to_finish) before the node goes away.

const W := 640
const H := 400
const MAX_ITER := 200

var _nodImageRect := TextureRect.new()
var _nodProgress := ProgressBar.new()
var _nodStatus := Label.new()
var _nodSpinner := ColorRect.new()

# --- A) group task state ---
var _intGroupId := -1
var _intRowArray: Array[PackedByteArray] = []
var _intRowsDone := 0
var _objRowsMutex := Mutex.new()
var _intStartMs := 0
var _fltZoom := 1.0

# --- B) worker thread state ---
var _objThread := Thread.new()
var _intQueueArray: Array[int] = []
var _objQueueMutex := Mutex.new()
var _objSemaphore := Semaphore.new()
var _bolQuit := false
var _nodResults := RichTextLabel.new()


func _ready() -> void:
	var nodColorRect := ColorRect.new()
	nodColorRect.color = Color(0.09, 0.1, 0.12)
	nodColorRect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(nodColorRect)
	var nodRow := HBoxContainer.new()
	nodRow.position = Vector2(20, 80)
	nodRow.add_theme_constant_override("separation", 20)
	add_child(nodRow)

	var nodLeft := VBoxContainer.new()
	nodRow.add_child(nodLeft)
	_nodImageRect.custom_minimum_size = Vector2(W, H)
	_nodImageRect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	nodLeft.add_child(_nodImageRect)
	_nodProgress.max_value = H
	nodLeft.add_child(_nodProgress)
	var nodButton := Button.new()
	nodButton.text = "A) Render Mandelbrot on all cores (click again to zoom)"
	nodButton.pressed.connect(_start_render)
	nodLeft.add_child(nodButton)
	nodLeft.add_child(_nodStatus)

	var nodRight := VBoxContainer.new()
	nodRight.custom_minimum_size = Vector2(380, 500)
	nodRow.add_child(nodRight)
	var nodLabel := Label.new()
	nodLabel.text = "B) Worker thread + job queue (count primes below N)"
	nodRight.add_child(nodLabel)
	var nodQueueBtn := Button.new()
	nodQueueBtn.text = "Queue 5 jobs"
	nodQueueBtn.pressed.connect(func() -> void:
		for intIndex in 5:
			_post_job(randi_range(200_000, 2_000_000)))
	nodRight.add_child(nodQueueBtn)
	_nodResults.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nodResults.scroll_following = true
	nodRight.add_child(_nodResults)
	_nodSpinner.size = Vector2(30, 30)
	_nodSpinner.pivot_offset = Vector2(15, 15)
	_nodSpinner.position = Vector2(1200, 90)
	_nodSpinner.color = Color(1, 0.6, 0.2)
	add_child(_nodSpinner)

	_objThread.start(_worker_loop)
	DemoOverlay.set_help("The orange square spins on the main thread - it never stutters while threads work.")


func _process(fltDelta: float) -> void:
	_nodSpinner.rotation += fltDelta * 5.0
	if _intGroupId == -1:
		return
	_objRowsMutex.lock()
	var intDone := _intRowsDone
	_objRowsMutex.unlock()
	_nodProgress.value = intDone
	if WorkerThreadPool.is_group_task_completed(_intGroupId):
		# Must always be called once per group task, even when completed, to free it.
		WorkerThreadPool.wait_for_group_task_completion(_intGroupId)
		_intGroupId = -1
		var intDataArray := PackedByteArray()
		for intPackedByteArrayArray in _intRowArray:
			intDataArray.append_array(intPackedByteArrayArray)
		var resImg := Image.create_from_data(W, H, false, Image.FORMAT_RGB8, intDataArray)
		_nodImageRect.texture = ImageTexture.create_from_image(resImg)
		_nodStatus.text = "Rendered %dx%d on %d threads in %d ms" % [W, H, OS.get_processor_count(), Time.get_ticks_msec() - _intStartMs]


# --- A) group task ------------------------------------------------------

func _start_render() -> void:
	if _intGroupId != -1:
		return
	_fltZoom *= 1.6 if _nodImageRect.texture else 1.0
	_intRowArray.resize(H)
	_intRowsDone = 0
	_intStartMs = Time.get_ticks_msec()
	# Calls _render_row(i) for i in 0..H-1, spread over the thread pool.
	_intGroupId = WorkerThreadPool.add_group_task(_render_row, H, -1, true, "Mandelbrot")
	_nodStatus.text = "Rendering..."


## Runs on worker threads. Only touches its own row + the mutex-guarded counter.
func _render_row(intY: int) -> void:
	var intRowArray := PackedByteArray()
	intRowArray.resize(W * 3)
	var vc2Center := Vector2(-0.745, 0.11)
	var fltScale := 3.0 / (W * _fltZoom)
	for intX in W:
		var vc2Complex := vc2Center + Vector2(intX - W / 2.0, intY - H / 2.0) * fltScale
		var vc2Z := Vector2.ZERO
		var intIndex := 0
		while intIndex < MAX_ITER and vc2Z.length_squared() < 4.0:
			vc2Z = Vector2(vc2Z.x * vc2Z.x - vc2Z.y * vc2Z.y, 2.0 * vc2Z.x * vc2Z.y) + vc2Complex
			intIndex += 1
		var colCol := Color.BLACK if intIndex == MAX_ITER else Color.from_hsv(fmod(float(intIndex) / 40.0, 1.0), 0.75, 1.0)
		intRowArray[intX * 3] = colCol.r8
		intRowArray[intX * 3 + 1] = colCol.g8
		intRowArray[intX * 3 + 2] = colCol.b8
	_objRowsMutex.lock()
	_intRowArray[intY] = intRowArray
	_intRowsDone += 1
	_objRowsMutex.unlock()


# --- B) long-lived worker ---------------------------------------------------

func _post_job(intLimit: int) -> void:
	_objQueueMutex.lock()
	_intQueueArray.append(intLimit)
	_objQueueMutex.unlock()
	_objSemaphore.post()  # wake the worker
	_nodResults.append_text("queued: primes below %d\n" % intLimit)


func _worker_loop() -> void:
	while true:
		_objSemaphore.wait()  # sleeps until post() - no busy-waiting
		_objQueueMutex.lock()
		var bolShouldQuit := _bolQuit
		var intLimit: int = _intQueueArray.pop_front() if not _intQueueArray.is_empty() else -1
		_objQueueMutex.unlock()
		if bolShouldQuit:
			return
		if intLimit < 0:
			continue
		var intStartMs := Time.get_ticks_msec()
		var intCount := _count_primes(intLimit)
		# Back to the main thread for anything touching nodes.
		_on_job_done.call_deferred(intLimit, intCount, Time.get_ticks_msec() - intStartMs)


static func _count_primes(intLimit: int) -> int:
	var intSieveArray := PackedByteArray()
	intSieveArray.resize(intLimit)
	intSieveArray.fill(1)
	var intCount := 0
	for intIndex in range(2, intLimit):
		if intSieveArray[intIndex] == 1:
			intCount += 1
			var intInner := intIndex * intIndex
			while intInner < intLimit:
				intSieveArray[intInner] = 0
				intInner += intIndex
	return intCount


func _on_job_done(intLimit: int, intCount: int, intMs: int) -> void:
	_nodResults.append_text("[done] %d primes below %d (%d ms)\n" % [intCount, intLimit, intMs])


func _exit_tree() -> void:
	_objQueueMutex.lock()
	_bolQuit = true
	_objQueueMutex.unlock()
	_objSemaphore.post()
	_objThread.wait_to_finish()  # always join threads before freeing
	if _intGroupId != -1:
		WorkerThreadPool.wait_for_group_task_completion(_intGroupId)
