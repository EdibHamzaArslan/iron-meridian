class_name Deposit extends Node3D

var pos := Vector2.ZERO
var amount := 0
var full := 1

func take(n: int) -> void:
	amount -= n
	scale = Vector3.ONE * maxf(0.25, sqrt(float(amount) / full))
	if amount <= 0:
		visible = false
