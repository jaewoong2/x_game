#pragma once
// 로컬 알림. 게임의 godot/game/notices.gd에서만 부른다. TelebeatPhotos.mm과 한 모듈로 묶인다.
@import UserNotifications;
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/builtin_vararg_methods.hpp>

class TelebeatNotices : public godot::RefCounted {
	GDCLASS(TelebeatNotices, godot::RefCounted)

	static UNUserNotificationCenter *center() {
		// The notification center throws when the host process has no bundle.
		return NSBundle.mainBundle.bundleIdentifier ? UNUserNotificationCenter.currentNotificationCenter : nil;
	}

	static void reply(godot::Callable done, const char *state) {
		dispatch_async(dispatch_get_main_queue(), ^{
			done.call_deferred(state);
		});
	}

	// granted, denied (just refused), blocked (refused earlier, iOS will not ask again),
	// unknown (never asked and prompt is false).
	static void ask(bool prompt, godot::Callable done) {
		UNUserNotificationCenter *notices = center();
		if (!notices) {
			reply(done, "unknown");
			return;
		}
		[notices getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
			if (settings.authorizationStatus == UNAuthorizationStatusDenied) {
				reply(done, "blocked");
			} else if (settings.authorizationStatus != UNAuthorizationStatusNotDetermined) {
				reply(done, "granted");
			} else if (!prompt) {
				reply(done, "unknown");
			} else {
				[notices requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound
						completionHandler:^(BOOL granted, NSError *) {
					reply(done, granted ? "granted" : "denied");
				}];
			}
		}];
	}

	static void plan(const godot::String &id, const godot::String &title, const godot::String &body, double seconds) {
		UNMutableNotificationContent *content = [UNMutableNotificationContent new];
		content.title = @(title.utf8().get_data());
		content.body = @(body.utf8().get_data());
		content.sound = UNNotificationSound.defaultSound;
		UNTimeIntervalNotificationTrigger *trigger =
				[UNTimeIntervalNotificationTrigger triggerWithTimeInterval:godot::MAX(seconds, 1.0) repeats:NO];
		[center() addNotificationRequest:[UNNotificationRequest requestWithIdentifier:@(id.utf8().get_data())
				content:content trigger:trigger] withCompletionHandler:nil];
	}

	static void clear(const godot::String &id) {
		NSArray<NSString *> *ids = @[ @(id.utf8().get_data()) ];
		[center() removePendingNotificationRequestsWithIdentifiers:ids];
		[center() removeDeliveredNotificationsWithIdentifiers:ids];
	}

protected:
	static void _bind_methods() {
		using namespace godot;
		ClassDB::bind_static_method("TelebeatNotices", D_METHOD("ask", "prompt", "done"), &TelebeatNotices::ask);
		ClassDB::bind_static_method("TelebeatNotices", D_METHOD("plan", "id", "title", "body", "seconds"), &TelebeatNotices::plan);
		ClassDB::bind_static_method("TelebeatNotices", D_METHOD("clear", "id"), &TelebeatNotices::clear);
	}
};
