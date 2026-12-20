//
// © 2024-present https://github.com/cengiz-pz
//

#import <Foundation/Foundation.h>

#import "share_plugin.h"
#import "share_plugin_bootstrap.h"

#import "core/config/engine.h"

// Hooking the iOS application delegate (Godot 4.8+):
// Plugins that need UIApplicationDelegate / UIWindowSceneDelegate callbacks register a
// service object with the engine's delegate. On Godot 4.8 the header and class were
// renamed; include "drivers/apple_embedded/godot_app_delegate_apple_embedded.h" and
// call [GDTAppDelegate addService:myService] (4.7 used "godot_app_delegate.h" and
// GDTApplicationDelegate). Register the service from the init function below.

SharePlugin *share_plugin;

void share_plugin_init() {
	NSLog(@"SharePlugin: Initializing plugin at timestamp: %f", [[NSDate date] timeIntervalSince1970]);
	share_plugin = memnew(SharePlugin);
	Engine::get_singleton()->add_singleton(Engine::Singleton("SharePlugin", share_plugin));
	NSLog(@"SharePlugin: Singleton registered");
}

void share_plugin_deinit() {
	NSLog(@"SharePlugin: Deinitializing plugin");
	if (share_plugin) {
		memdelete(share_plugin);
		share_plugin = nullptr;
	}
}
