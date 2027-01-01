class_name Errands
## Waits for things that are being drawn on another thread.


## The other thread sometimes needs this one to pass something on to the graphics card. If we only stood
## here and waited, it'd be waiting for us as well, and the game would freeze.
static func finish(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_usec(200)
	WorkerThreadPool.wait_for_task_completion(task)
