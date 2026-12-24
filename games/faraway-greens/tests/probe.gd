extends SceneTree
## Dev tool, not part of the check: what each part of the picture costs on this graphics
## chip, in GPU milliseconds a frame, from one view. Not headless:
##   godot --path games/faraway-greens --resolution 1920x1080 --script res://tests/probe.gd -- cloudpine 1

var main: Node
var rid: RID


func _initialize() -> void:
	_run()


func _measure(label: String) -> void:
	for i in 12:
		await process_frame
	var gpu := 0.0
	var cpu := 0.0
	for i in 40:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	print("%-28s gpu %6.2f ms   render cpu %5.2f ms" % [label, gpu / 40.0, cpu / 40.0])


func _run() -> void:
	await process_frame
	var records: Node = root.get_node("Records")
	records.path = "user://demo/records.json"
	records.reset()
	var settings: Node = root.get_node("Settings")
	settings.path = "user://demo/settings.cfg"
	settings.picture = 1
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var args := OS.get_cmdline_user_args()
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	for i in 60:
		await process_frame
	await main.start_course(args[0] if args.size() > 0 else "cloudpine", int(args[1]) - 1 if args.size() > 1 else 0)
	main.play.rig.skip_intro()
	for i in 150:
		await process_frame
	var view: Node3D = main.view
	var env: Environment = view.environment
	await _measure("balanced, everything")
	env.ssao_enabled = false
	await _measure("- ssao")
	env.glow_enabled = false
	await _measure("- glow")
	root.msaa_3d = Viewport.MSAA_DISABLED
	await _measure("- msaa")
	view.sun.shadow_enabled = false
	await _measure("- shadows")
	for n: Node in view.get_children():
		if n is MultiMeshInstance3D:
			n.visible = false
	await _measure("- plants")
	for n: Node in view.get_children():
		if n is MeshInstance3D and n.mesh is PlaneMesh:
			n.visible = false
	await _measure("- water")
	main.play.golfer.visible = false
	main.play.paused = true
	await _measure("- golfer")
	for n: Node in view.get_children():
		if n is MeshInstance3D and n.custom_aabb.size.x > 10.0:
			n.visible = false
	await _measure("- land")
	main.hud.visible = false
	await _measure("- hud (sky only left)")
	quit()
