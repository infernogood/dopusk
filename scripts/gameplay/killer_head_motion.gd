class_name KillerHeadMotion
extends RefCounted

# Killer faces model-local +X. Resolve anatomical axes through the imported
# armature and bone rests instead of assuming that bone X means pitch.
var skeleton: Skeleton3D
var bones: Array[int] = []
var rest_rotations: Array[Quaternion] = []
var pitch_axes: Array[Vector3] = []
var yaw_axes: Array[Vector3] = []
var roll_axes: Array[Vector3] = []
var elapsed: float = 0.0
var raise_degrees: float = 48.0
var camera: Camera3D

func setup(person: Node3D, feed_camera: Camera3D) -> void:
	camera = feed_camera
	for player: AnimationPlayer in person.find_children("*", "AnimationPlayer", true, false):
		player.stop()
	for candidate: Skeleton3D in person.find_children("*", "Skeleton3D", true, false):
		var neck := candidate.find_bone("mixamorig_Neck")
		var head := candidate.find_bone("mixamorig_Head")
		if neck < 0 or head < 0:
			continue
		skeleton = candidate
		bones.assign([neck, head])
		for bone in bones:
			var rest_basis := (skeleton.global_basis * skeleton.get_bone_global_rest(bone).basis).orthonormalized()
			var to_local := rest_basis.inverse() * person.global_basis.orthonormalized()
			rest_rotations.append(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
			pitch_axes.append((to_local * Vector3.BACK).normalized())
			yaw_axes.append((to_local * Vector3.UP).normalized())
			roll_axes.append((to_local * Vector3.RIGHT).normalized())
		reset()
		return
	push_warning("Killer head motion requires the Mixamo Neck and Head bones.")

func reset() -> void:
	elapsed = 0.0
	if skeleton == null:
		return
	for i in bones.size():
		skeleton.set_bone_pose_rotation(bones[i], rest_rotations[i])

func advance(delta: float) -> void:
	if skeleton == null:
		return
	elapsed += maxf(delta, 0.0)
	# A brief anticipation, an uneven rise, then a small overshoot and settle.
	# The head follows the neck late; both finish in the raised pose.
	for i in bones.size():
		var time := maxf(0.0, elapsed - float(i) * 0.18)
		var lift := _lift(time)
		var weight := 0.3 if i == 0 else 0.7
		var settle := smoothstep(3.4, 4.0, time)
		var breath := sin((time - 4.0) * 1.7) * 0.45 * settle
		var pitch := deg_to_rad(raise_degrees * weight * lift + breath * weight)
		var turn := deg_to_rad(8.0 * weight * smoothstep(1.2, 3.4, time))
		var lean := deg_to_rad(-6.0 * weight * smoothstep(0.8, 3.1, time))
		var offset := Quaternion(yaw_axes[i], turn) * Quaternion(pitch_axes[i], pitch) * Quaternion(roll_axes[i], lean)
		skeleton.set_bone_pose_rotation(bones[i], (rest_rotations[i] * offset).normalized())
	_aim_at_camera(smoothstep(0.8, 3.6, elapsed))

func _aim_at_camera(amount: float) -> void:
	if camera == null or amount <= 0.0:
		return
	var head := bones[1]
	var world_pose := skeleton.global_transform * skeleton.get_bone_global_pose(head)
	var world_basis := world_pose.basis.orthonormalized()
	var target := (camera.global_position - world_pose.origin).normalized()
	# Local +X is the face's forward axis in this rig. Correct the final gaze
	# toward the actual feed camera, including its height and lateral offset.
	var correction := Quaternion(world_basis.x, target)
	var aimed := Basis(Quaternion.IDENTITY.slerp(correction, amount)) * world_basis
	var parent := skeleton.get_bone_parent(head)
	var parent_basis := (skeleton.global_basis * skeleton.get_bone_global_pose(parent).basis).orthonormalized()
	skeleton.set_bone_pose_rotation(head, (parent_basis.inverse() * aimed).get_rotation_quaternion().normalized())

func _lift(time: float) -> float:
	if time < 0.45:
		return 0.0
	if time < 0.8:
		return -0.08 * smoothstep(0.45, 0.8, time)
	if time < 2.9:
		return lerpf(-0.08, 1.04, smoothstep(0.8, 2.9, time))
	return lerpf(1.04, 1.0, smoothstep(2.9, 3.6, time))
