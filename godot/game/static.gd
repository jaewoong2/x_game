extends Control

# 채널을 돌리는 동안 TV 화면에만 잠깐 나오는 지지직. 번쩍이지 않게 한 번에 옅어지기만 한다.
const DURATION := 0.22
var age := 0.0

func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://game/static.gdshader")

func _process(delta: float) -> void:
	age += delta
	if age >= DURATION:
		queue_free()
	else:
		material.set_shader_parameter("progress", age / DURATION)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color.WHITE)
