#
# © 2024-present https://github.com/cengiz-pz
#

class_name SharedData extends RefCounted

const DATA_KEY_TITLE := &"title"
const DATA_KEY_SUBJECT := &"subject"
const DATA_KEY_CONTENT := &"content"
const DATA_KEY_FILE_PATH := &"file_path"
const DATA_KEY_MIME_TYPE := &"mime_type"
const DATA_KEY_CUSTOM_THRESHOLD_MS := &"custom_threshold"
const DATA_KEY_LINK_URL := &"link_url"
const DATA_KEY_PREVIEW_IMAGE_PATH := &"preview_image_path"

const PREVIEW_IMAGE_FILE_NAME := "tmp_share_preview_img.png"

var _data: Dictionary


func _init() -> void:
	_data = {}


func set_title(a_title: String) -> SharedData:
	_data[DATA_KEY_TITLE] = a_title
	return self


func set_subject(a_subject: String) -> SharedData:
	_data[DATA_KEY_SUBJECT] = a_subject
	return self


func set_content(a_content: String) -> SharedData:
	_data[DATA_KEY_CONTENT] = a_content
	return self


func set_file_path(a_file_path: String) -> SharedData:
	_data[DATA_KEY_FILE_PATH] = a_file_path
	return self


func set_mime_type(a_mime_type: String) -> SharedData:
	_data[DATA_KEY_MIME_TYPE] = a_mime_type
	return self


func set_custom_threshold(a_threshold_ms: int) -> SharedData:
	_data[DATA_KEY_CUSTOM_THRESHOLD_MS] = a_threshold_ms
	return self


## [b]iOS only.[/b] Sets an http(s) URL shown in the share sheet header. When no preview
## image is set, iOS fetches the page's preview image (up to 3 seconds) before showing the
## share sheet. The URL is [b]not[/b] added to the shared content; include it in the
## content yourself if recipients should receive it.
func set_link_url(a_url: String) -> SharedData:
	_data[DATA_KEY_LINK_URL] = a_url
	return self


## [b]iOS only.[/b] Sets the image file shown in the share sheet header. The image is
## [b]not[/b] shared.
func set_preview_image_path(a_path: String) -> SharedData:
	_data[DATA_KEY_PREVIEW_IMAGE_PATH] = a_path
	return self


## [b]iOS only.[/b] Saves [param a_texture] to a temporary PNG and uses it as the share
## sheet header image. The image is [b]not[/b] shared.
func set_preview_texture(a_texture: Texture2D) -> SharedData:
	var __path: String = OS.get_user_data_dir().path_join(PREVIEW_IMAGE_FILE_NAME)
	var __error: Error = a_texture.get_image().save_png(__path)
	if __error == OK:
		_data[DATA_KEY_PREVIEW_IMAGE_PATH] = __path
	else:
		GmpLogger.log_error("Failed to save share preview image: %s" % error_string(__error))
	return self


func get_raw_data() -> Dictionary:
	return _data
