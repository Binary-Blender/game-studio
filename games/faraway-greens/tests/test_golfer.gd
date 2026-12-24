extends RefCounted
## The golfer looks like someone playing golf: head up off the chest, eyes on the ball. (Until
## 0.2.3 they looked for it at their own feet, and the head folded right down.)

const Defs := preload("res://sim/defs.gd")
const Golfer := preload("res://game/golfer.gd")


func run(t) -> void:
	var golfer := Golfer.new()
	t.add_child(golfer)
	var ball := Vector3(0, Defs.BALL_R, 0)
	golfer.stand(ball, Vector3.RIGHT, Vector3.UP)
	var bones: Skeleton3D = golfer._skeleton
	var head := bones.find_bone("head")
	for club in Defs.CLUBS.size():
		golfer.take(club)
		for u: float in [0.0, 0.5, 1.0, 1.5, 2.0]:
			golfer.to(u)
			var pose := bones.global_transform.orthonormalized() * bones.get_bone_global_pose(head)
			var turned := pose.basis.orthonormalized() * bones.get_bone_global_rest(head).basis.orthonormalized().inverse()
			var bowed := rad_to_deg((turned * Vector3.UP).angle_to(Vector3.UP))
			var gaze := turned * Vector3(0, 0, 1)
			var to_ball := ball - bones.global_transform * bones.get_bone_global_pose(head).origin
			var off := rad_to_deg(Vector2(gaze.x, gaze.z).angle_to(Vector2(to_ball.x, to_ball.z)))
			t.check(bowed > 20.0 and bowed < 56.0, "%s at %.1f: the head is bowed, not folded over (%.0f degrees)" % [Defs.CLUBS[club].name, u, bowed])
			t.check(absf(off) < 25.0, "%s at %.1f: and faces the ball (%.0f degrees off)" % [Defs.CLUBS[club].name, u, off])
	golfer.queue_free()
	await t.get_tree().process_frame
