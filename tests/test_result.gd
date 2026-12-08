extends RefCounted


static func finish(
	tree: SceneTree,
	failures: Array[String],
	success_marker: String,
	failure_marker: String
) -> void:
	if failures.is_empty():
		print(success_marker)
		tree.quit()
		return

	for failure in failures:
		print("FAIL: ", failure)
	print("%s count=%d" % [failure_marker, failures.size()])
	tree.quit(1)
