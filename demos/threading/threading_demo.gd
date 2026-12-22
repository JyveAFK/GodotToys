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

var _image_rect := TextureRect.new()
var _progress := ProgressBar.new()
var _status := Label.new()
var _spinner := ColorRect.new()

# --- A) group task state ---
var _group_id := -1
var _rows: Array[PackedByteArray] = []
var _rows_done := 0
var _rows_mutex := Mutex.new()
var _start_ms := 0
var _zoom := 1.0

# --- B) worker thread state ---
var _thread := Thread.new()
var _queue: Array[int] = []
var _queue_mutex := Mutex.new()
var _semaphore := Semaphore.new()
var _quit := false
var _results := RichTextLabel.new()


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.position = Vector2(20, 80)
	row.add_theme_constant_override("separation", 20)
	add_child(row)

	var left := VBoxContainer.new()
	row.add_child(left)
	_image_rect.custom_minimum_size = Vector2(W, H)
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	left.add_child(_image_rect)
	_progress.max_value = H
	left.add_child(_progress)
	var b := Button.new()
	b.text = "A) Render Mandelbrot on all cores (click again to zoom)"
	b.pressed.connect(_start_render)
	left.add_child(b)
	left.add_child(_status)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(380, 500)
	row.add_child(right)
	var l := Label.new()
	l.text = "B) Worker thread + job queue (count primes below N)"
	right.add_child(l)
	var queue_btn := Button.new()
	queue_btn.text = "Queue 5 jobs"
	queue_btn.pressed.connect(func() -> void:
		for i in 5:
			_post_job(randi_range(200_000, 2_000_000)))
	right.add_child(queue_btn)
	_results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results.scroll_following = true
	right.add_child(_results)
	_spinner.size = Vector2(30, 30)
	_spinner.pivot_offset = Vector2(15, 15)
	_spinner.position = Vector2(1200, 90)
	_spinner.color = Color(1, 0.6, 0.2)
	add_child(_spinner)

	_thread.start(_worker_loop)
	DemoOverlay.set_help("The orange square spins on the main thread - it never stutters while threads work.")


func _process(delta: float) -> void:
	_spinner.rotation += delta * 5.0
	if _group_id == -1:
		return
	_rows_mutex.lock()
	var done := _rows_done
	_rows_mutex.unlock()
	_progress.value = done
	if WorkerThreadPool.is_group_task_completed(_group_id):
		# Must always be called once per group task, even when completed, to free it.
		WorkerThreadPool.wait_for_group_task_completion(_group_id)
		_group_id = -1
		var data := PackedByteArray()
		for r in _rows:
			data.append_array(r)
		var img := Image.create_from_data(W, H, false, Image.FORMAT_RGB8, data)
		_image_rect.texture = ImageTexture.create_from_image(img)
		_status.text = "Rendered %dx%d on %d threads in %d ms" % [W, H, OS.get_processor_count(), Time.get_ticks_msec() - _start_ms]


# --- A) group task ------------------------------------------------------

func _start_render() -> void:
	if _group_id != -1:
		return
	_zoom *= 1.6 if _image_rect.texture else 1.0
	_rows.resize(H)
	_rows_done = 0
	_start_ms = Time.get_ticks_msec()
	# Calls _render_row(i) for i in 0..H-1, spread over the thread pool.
	_group_id = WorkerThreadPool.add_group_task(_render_row, H, -1, true, "Mandelbrot")
	_status.text = "Rendering..."


## Runs on worker threads. Only touches its own row + the mutex-guarded counter.
func _render_row(y: int) -> void:
	var row := PackedByteArray()
	row.resize(W * 3)
	var center := Vector2(-0.745, 0.11)
	var scale := 3.0 / (W * _zoom)
	for x in W:
		var c := center + Vector2(x - W / 2.0, y - H / 2.0) * scale
		var z := Vector2.ZERO
		var i := 0
		while i < MAX_ITER and z.length_squared() < 4.0:
			z = Vector2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + c
			i += 1
		var col := Color.BLACK if i == MAX_ITER else Color.from_hsv(fmod(float(i) / 40.0, 1.0), 0.75, 1.0)
		row[x * 3] = col.r8
		row[x * 3 + 1] = col.g8
		row[x * 3 + 2] = col.b8
	_rows_mutex.lock()
	_rows[y] = row
	_rows_done += 1
	_rows_mutex.unlock()


# --- B) long-lived worker ---------------------------------------------------

func _post_job(n: int) -> void:
	_queue_mutex.lock()
	_queue.append(n)
	_queue_mutex.unlock()
	_semaphore.post()  # wake the worker
	_results.append_text("queued: primes below %d\n" % n)


func _worker_loop() -> void:
	while true:
		_semaphore.wait()  # sleeps until post() - no busy-waiting
		_queue_mutex.lock()
		var should_quit := _quit
		var n: int = _queue.pop_front() if not _queue.is_empty() else -1
		_queue_mutex.unlock()
		if should_quit:
			return
		if n < 0:
			continue
		var t0 := Time.get_ticks_msec()
		var count := _count_primes(n)
		# Back to the main thread for anything touching nodes.
		_on_job_done.call_deferred(n, count, Time.get_ticks_msec() - t0)


static func _count_primes(n: int) -> int:
	var sieve := PackedByteArray()
	sieve.resize(n)
	sieve.fill(1)
	var count := 0
	for i in range(2, n):
		if sieve[i] == 1:
			count += 1
			var j := i * i
			while j < n:
				sieve[j] = 0
				j += i
	return count


func _on_job_done(n: int, count: int, ms: int) -> void:
	_results.append_text("[done] %d primes below %d (%d ms)\n" % [count, n, ms])


func _exit_tree() -> void:
	_queue_mutex.lock()
	_quit = true
	_queue_mutex.unlock()
	_semaphore.post()
	_thread.wait_to_finish()  # always join threads before freeing
	if _group_id != -1:
		WorkerThreadPool.wait_for_group_task_completion(_group_id)
