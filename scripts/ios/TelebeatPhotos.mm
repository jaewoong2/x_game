@import Photos;
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/builtin_vararg_methods.hpp>
#include "TelebeatNotices.h"

using namespace godot;

class TelebeatPhotos : public RefCounted {
	GDCLASS(TelebeatPhotos, RefCounted)

	static void save_png(const PackedByteArray &png, Callable done) {
		if (png.is_empty() || ![NSBundle.mainBundle objectForInfoDictionaryKey:@"NSPhotoLibraryAddUsageDescription"]) {
			done.call_deferred("failed");
			return;
		}
		// Copy the preview before the permission prompt. Its viewport may disappear.
		NSData *data = [NSData dataWithBytes:png.ptr() length:png.size()];
		[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
			if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
				dispatch_async(dispatch_get_main_queue(), ^{
					done.call_deferred("denied");
				});
				return;
			}
			[[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
				PHAssetCreationRequest *asset = [PHAssetCreationRequest creationRequestForAsset];
				[asset addResourceWithType:PHAssetResourceTypePhoto data:data options:nil];
			} completionHandler:^(BOOL success, NSError *) {
				dispatch_async(dispatch_get_main_queue(), ^{
					done.call_deferred(success ? "saved" : "failed");
				});
			}];
		}];
	}

protected:
	static void _bind_methods() {
		ClassDB::bind_static_method("TelebeatPhotos", D_METHOD("save_png", "png", "done"), &TelebeatPhotos::save_png);
	}
};

extern "C" GDExtensionBool GDE_EXPORT telebeat_photos_init(GDExtensionInterfaceGetProcAddress api,
		GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
	GDExtensionBinding::InitObject init(api, library, initialization);
	init.register_initializer([](ModuleInitializationLevel level) {
		if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
			GDREGISTER_CLASS(TelebeatPhotos);
			GDREGISTER_CLASS(TelebeatNotices);
		}
	});
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}
