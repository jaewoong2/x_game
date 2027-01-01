extends SceneTree

# ./scripts/run-godot.command --audio-driver Dummy --script "$PWD/scripts/claw-photo.gd"
# 인형뽑기 무대의 집게와 동물 원화로 #37 업적 사진을 찍는다.
class Photo extends "res://game/arcade/claw_stage.gd":
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),P.NIGHT)
		window(-14,size.y+12)
		for i in 6:
			doll([2,3,1][i%3],Vector2(68+74*i,442-22*(i%2)),124,(i-3)*.16)
		for i in 9:
			sparkle(Vector2(256,260)+Vector2.RIGHT.rotated(i*TAU/9)*181,20,LIGHT)
		doll(4,Vector2(264,251),284,.11,Color.WHITE,true)
		claw(Vector2(260,95),0,239,1)
		doll(0,Vector2(144,342),154,-.28)

func _initialize() -> void:
	shoot.call_deferred()

func shoot() -> void:
	var camera := SubViewport.new()
	camera.size = Vector2i(512,512)
	camera.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(camera)
	var stage := Photo.new()
	stage.size = camera.size
	camera.add_child(stage)
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var error := camera.get_texture().get_image().save_png("res://art/achievements_claw.png")
	quit(error)
