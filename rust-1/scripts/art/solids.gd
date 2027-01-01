class_name Solids
extends RefCounted
## Gives a body the exact shape of a model, so one can walk on it and into it.


static func from_model(body: CollisionObject3D, model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var at := part.transform
		var parent := part.get_parent() as Node3D
		while parent != body:
			at = parent.transform * at
			parent = parent.get_parent() as Node3D
		var shape := CollisionShape3D.new()
		shape.shape = part.mesh.create_trimesh_shape()
		shape.transform = at
		body.add_child(shape)
