extends SceneTree

# 내보내기 전에 실제 네이티브 모듈의 등록과 비동기 응답을 확인한다.
# 빈 PNG는 iOS에서도 권한 요청이나 사진 추가 없이 거절된다.
var reply := ""

func _initialize() -> void:
	check_photos.call_deferred()

func check_photos() -> void:
	if not ClassDB.class_exists(&"TelebeatPhotos"):
		printerr("사진 저장 모듈이 없습니다")
		quit(1)
		return
	var done := func(result: String): reply = result
	ClassDB.class_call_static(&"TelebeatPhotos",&"save_png",PackedByteArray(),done)
	await process_frame
	if reply!="failed":
		printerr("사진 저장 모듈 응답 오류")
		quit(1)
		return
	print("사진 저장 모듈 확인 완료")
	quit()
