#
# Copyright (c) 2026-present Godot Mobile Plugins (https://github.com/godot-mobile-plugins)
#

# Checks how the Share node behaves when the mobile (Android/iOS) part of the plugin is
# missing, as on a desktop build: it must report the missing singleton and fail safely. The tests
# run on a Godot editor build, like a project run from the editor, so the missing singleton is
# reported as a warning; exported builds report it as an error.
extends IntegrationTest

const SINGLETON_NAME: String = "SharePlugin"
const NOT_INITIALIZED: String = "SharePlugin plugin not initialized"

var _node: Share


func before_each() -> void:
	_node = Share.new()


func after_each() -> void:
	if is_instance_valid(_node):
		_node.free()
	_node = null


func test_native_singleton_is_not_available() -> void:
	assert_false(Engine.has_singleton(SINGLETON_NAME), "no native plugin is expected in headless desktop Godot")


func test_ready_warns_about_missing_singleton() -> void:
	await _add_node()


func test_share_text_reports_missing_plugin() -> void:
	await _add_node()
	_node.share_text("title", "subject", "content")
	expect_error(NOT_INITIALIZED)


func test_share_file_reports_missing_plugin() -> void:
	await _add_node()
	_node.share_file("/tmp/missing.txt", Share.MIME_TYPE_TEXT, "title", "subject", "content")
	expect_error(NOT_INITIALIZED)


func test_share_data_reports_missing_plugin() -> void:
	await _add_node()
	_node.share_data(SharedData.new().set_content("content").set_mime_type(Share.MIME_TYPE_TEXT))
	expect_error(NOT_INITIALIZED)


func test_set_share_target_reports_missing_plugin() -> void:
	await _add_node()
	_node.set_share_target(true)
	expect_error(NOT_INITIALIZED)


func test_is_share_target_returns_false() -> void:
	await _add_node()
	assert_false(_node.is_share_target(), "is_share_target() must be false without the native plugin")


func test_get_received_data_returns_null() -> void:
	await _add_node()
	assert_eq(_node.get_received_data(), null)


func test_application_resumed_retries_singleton_lookup() -> void:
	await _add_node()
	_node.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	expect_warning("%s singleton not found on this platform!" % SINGLETON_NAME)


func test_signals_are_declared() -> void:
	var __expected: Dictionary = {
		"share_completed": [TYPE_STRING],
		"share_failed": [TYPE_STRING],
		"share_canceled": [],
		"share_received": [TYPE_OBJECT],
	}
	for __name: String in __expected:
		assert_true(_node.has_signal(__name), "%s signal must exist" % __name)
		for __signal in _node.get_signal_list():
			if __signal.name == __name:
				var __types: Array = []
				for __arg in __signal.args:
					__types.append(__arg.type)
				assert_eq(__types, __expected[__name], "%s argument types" % __name)


func test_shared_data_uses_native_keys() -> void:
	var __data: Dictionary = (
		SharedData
		. new()
		. set_title("title")
		. set_subject("subject")
		. set_content("content")
		. set_file_path("/tmp/file.png")
		. set_mime_type(Share.MIME_TYPE_IMAGE)
		. set_link_url("https://example.com")
		. set_preview_image_path("/tmp/preview.png")
		. get_raw_data()
	)
	assert_eq(
		__data,
		{
			"title": "title",
			"subject": "subject",
			"content": "content",
			"file_path": "/tmp/file.png",
			"mime_type": "image/*",
			"link_url": "https://example.com",
			"preview_image_path": "/tmp/preview.png",
		}
	)


func _add_node() -> void:
	tree.root.add_child(_node)
	await wait_frames()
	expect_warning("%s singleton not found on this platform!" % SINGLETON_NAME)
