extends SceneTree
## Run from the project root after Godot --headless --editor --import.
## Suites: tests/{core,weapons,integration}/test_*.gd, RefCounted with
## run(tree: SceneTree) -> Dictionary {checks: int, failures: Array[String]}.

const TEST_DIRS: Array[String] = ["res://tests/core", "res://tests/weapons", "res://tests/integration"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var total_checks := 0
	var total_failures := 0
	var suite_count := 0
	for directory in TEST_DIRS:
		if not DirAccess.dir_exists_absolute(directory):
			print("NOT PRESENT: ", directory, " (not implemented yet)")
			continue
		var files := DirAccess.get_files_at(directory)
		files.sort()
		var found_suite := false
		for filename in files:
			if not filename.begins_with("test_") or not filename.ends_with(".gd"):
				continue
			found_suite = true
			suite_count += 1
			var path := directory.path_join(filename)
			var script := load(path) as Script
			if script == null or not script.can_instantiate():
				printerr("FAIL: cannot instantiate ", path)
				total_failures += 1
				continue
			var suite: Object = script.new()
			if not suite.has_method("run"):
				printerr("FAIL: suite has no run() ", path)
				total_failures += 1
				continue
			var result: Variant = suite.call("run", self)
			if not result is Dictionary or not result.has_all(["checks", "failures"]):
				printerr("FAIL: invalid suite result ", path)
				total_failures += 1
				continue
			var count: int = int(result["checks"])
			var failures: Variant = result["failures"]
			if count <= 0 or not failures is Array:
				printerr("FAIL: empty/invalid suite ", path)
				total_failures += 1
				continue
			total_checks += count
			total_failures += failures.size()
			for failure in failures:
				printerr("FAIL: ", path, ": ", failure)
			print("SUITE: ", path, " | checks=", count, " failures=", failures.size())
		if not found_suite:
			print("NOT PRESENT: no test suites in ", directory)
	if suite_count == 0:
		printerr("FAIL: no test suites discovered")
		total_failures += 1
	print("RESULT: suites=", suite_count, " checks=", total_checks, " failures=", total_failures)
	quit(0 if total_failures == 0 else 1)
