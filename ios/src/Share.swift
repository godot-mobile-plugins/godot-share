//
// © 2024-present https://github.com/cengiz-pz
//

import Foundation
import LinkPresentation
import OSLog
import UIKit

private let mimeTypeText = "text/plain"
private let mimeTypeImage = "image/*"

// Enum to represent the result of the share operation
@objc public enum ShareResult: Int {
	case completed
	case failed
	case canceled
}

@available(iOS 16.0, *)
@objcMembers public class Share: NSObject {

	private static let logger = Logger(subsystem: "org.godotengine.plugin", category: "Share")

	/// Maximum time to wait for a remote link preview before presenting the share sheet anyway.
	static let linkPreviewFetchTimeout: TimeInterval = 3.0

	let title: String?
	let subject: String?
	let content: String?
	let filePath: String?
	let mimeType: String?
	let linkUrl: String?
	let previewImagePath: String?

	public typealias ShareCompletionHandler = (ShareResult, String?) -> Void

	/// Initializes the Share object with optional values.
	/// - Parameters:
	///   - title: The title shown in the share sheet header (optional)
	///   - subject: The subject line for shared item, e.g. e-mail subject (optional)
	///   - content: The text content (optional)
	///   - filePath: Path to an attachment (optional)
	///   - mimeType: MIME type of the attachment (optional)
	///   - linkUrl: http(s) URL shown in the share sheet header; its preview image is
	///     fetched when no preview image is given. It is NOT added to the shared items. (optional)
	///   - previewImagePath: Path to an image shown in the share sheet header.
	///     It is NOT added to the shared items. (optional)
	init(title: String? = nil,
			subject: String? = nil,
			content: String? = nil,
			filePath: String? = nil,
			mimeType: String? = nil,
			linkUrl: String? = nil,
			previewImagePath: String? = nil) {

		self.title = title
		self.subject = subject
		self.content = content
		self.filePath = filePath
		self.mimeType = mimeType
		self.linkUrl = linkUrl
		self.previewImagePath = previewImagePath
	}

	// MARK: - Item building

	/// Builds the raw array of items that will be shared.
	func buildItemsToShare() -> [Any] {
		var items: [Any] = []

		if let content = content, !content.isEmpty {
			items.append(content as NSString)
		}

		if let filePath = filePath, let mimeType = mimeType {
			let path = Self.stripFileScheme(filePath)
			if mimeType == mimeTypeImage || mimeType.hasPrefix("image/"),
				let image = UIImage(contentsOfFile: path) {
				items.append(image)
			} else {
				items.append(URL(fileURLWithPath: path))
			}
		}

		return items
	}

	/// Wraps the raw items in `ShareItemSource`s so that the share sheet receives the
	/// subject and header metadata. Only the first item supplies link metadata.
	func buildActivityItems(from items: [Any], metadata: LPLinkMetadata?) -> [Any] {
		return items.enumerated().map { index, item in
			ShareItemSource(item: item, subject: subject, metadata: index == 0 ? metadata : nil)
		}
	}

	// MARK: - Metadata

	/// Returns the parsed http(s) link URL, or nil when absent or invalid.
	var parsedLinkUrl: URL? {
		guard let trimmed = linkUrl?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
			return nil
		}
		guard let url = URL(string: trimmed), url.host != nil else {
			return nil
		}
		let scheme = url.scheme?.lowercased()
		return scheme == "http" || scheme == "https" ? url : nil
	}

	/// Loads the preview image, or nil when absent or unreadable.
	func loadPreviewImage() -> UIImage? {
		guard let previewImagePath = previewImagePath, !previewImagePath.isEmpty else {
			return nil
		}
		return UIImage(contentsOfFile: Self.stripFileScheme(previewImagePath))
	}

	/// The text shown as the share sheet header title: `title`, falling back to `subject`.
	var headerTitle: String? {
		if let title = title, !title.isEmpty { return title }
		if let subject = subject, !subject.isEmpty { return subject }
		return nil
	}

	/// Builds the share sheet header metadata from the locally available values.
	/// Returns nil when there is nothing to customize, so iOS keeps its default header.
	/// - Parameters:
	///   - items: The raw shared items; a shared image is used as the header image fallback.
	///   - fetched: Metadata fetched remotely for `linkUrl`, if any.
	func buildLinkMetadata(items: [Any], fetched: LPLinkMetadata? = nil) -> LPLinkMetadata? {
		let headerTitle = headerTitle
		let url = parsedLinkUrl
		let previewImage = loadPreviewImage()

		guard headerTitle != nil || url != nil || previewImage != nil else {
			return nil
		}

		let metadata = fetched ?? LPLinkMetadata()

		if let headerTitle = headerTitle {
			metadata.title = headerTitle
		}

		if let url = url {
			metadata.originalURL = url
			metadata.url = metadata.url ?? url
		}

		if let previewImage = previewImage {
			let provider = NSItemProvider(object: previewImage)
			metadata.imageProvider = provider
			metadata.iconProvider = provider
		} else if metadata.imageProvider == nil && metadata.iconProvider == nil,
			let sharedImage = items.first(where: { $0 is UIImage }) as? UIImage {
			// Without explicit metadata iOS would show the shared image; keep doing so.
			let provider = NSItemProvider(object: sharedImage)
			metadata.imageProvider = provider
			metadata.iconProvider = provider
		}

		return metadata
	}

	/// Fetches remote metadata for `linkUrl` when no preview image was supplied, then calls
	/// `completion` on the main thread with the final header metadata.
	private func resolveLinkMetadata(items: [Any], completion: @escaping (LPLinkMetadata?) -> Void) {
		guard let url = parsedLinkUrl, loadPreviewImage() == nil else {
			completion(buildLinkMetadata(items: items))
			return
		}

		Self.logger.debug("Fetching link preview for \(url.absoluteString)")

		DispatchQueue.main.async {
			let provider = LPMetadataProvider()
			provider.timeout = Self.linkPreviewFetchTimeout
			provider.startFetchingMetadata(for: url) { fetched, error in
				if let error = error {
					Self.logger.info("Link preview fetch failed: \(error.localizedDescription)")
				}
				DispatchQueue.main.async {
					completion(self.buildLinkMetadata(items: items, fetched: fetched))
				}
			}
		}
	}

	// MARK: - Presentation

	/// Configures the popover presentation for iPad.
	private func configurePopoverIfNeeded(for activityVC: UIActivityViewController,
										in viewController: UIViewController) {
		guard UIDevice.current.userInterfaceIdiom == .pad else { return }

		let midPoint = CGPoint(x: viewController.view.bounds.midX,
								y: viewController.view.bounds.midY)
		activityVC.popoverPresentationController?.sourceView = viewController.view
		activityVC.popoverPresentationController?.sourceRect = CGRect(origin: midPoint,
																		size: .zero)
		activityVC.popoverPresentationController?.permittedArrowDirections = []
	}

	func share(completionHandler: @escaping ShareCompletionHandler) {
		Self.logger.debug("SharePlugin.share called")

		guard let viewController = ActiveViewController.getActiveViewController() else {
			Self.logger.error("No active view controller found")
			completionHandler(.failed, "No active view controller found")
			return
		}

		let itemsToShare = buildItemsToShare()

		guard !itemsToShare.isEmpty else {
			Self.logger.info("No items to share")
			completionHandler(.failed, "No items to share")
			return
		}

		resolveLinkMetadata(items: itemsToShare) { metadata in
			let activityVC = UIActivityViewController(
				activityItems: self.buildActivityItems(from: itemsToShare, metadata: metadata),
				applicationActivities: nil)
			activityVC.excludedActivityTypes = [.print, .assignToContact, .addToReadingList, .markupAsPDF]

			self.configurePopoverIfNeeded(for: activityVC, in: viewController)

			// Completion handler
			activityVC.completionWithItemsHandler = { activityType, completed, _, error in
				if completed {
					Self.logger.debug("Share completed via \(activityType?.rawValue ?? "unknown")")
					completionHandler(.completed, activityType?.rawValue)
				} else if let error = error {
					Self.logger.error("Share failed: \(error.localizedDescription)")
					completionHandler(.failed, error.localizedDescription)
				} else {
					Self.logger.debug("Share canceled")
					completionHandler(.canceled, nil)
				}
			}

			// Present on main thread
			DispatchQueue.main.async {
				viewController.present(activityVC, animated: true, completion: nil)
			}
		}
	}

	// MARK: - Helpers

	static func stripFileScheme(_ path: String) -> String {
		return path.replacingOccurrences(of: "file://", with: "")
	}
}

/// Supplies a shared item to `UIActivityViewController` together with its subject
/// (used e.g. by Mail) and the share sheet header metadata (title, URL and image).
final class ShareItemSource: NSObject, UIActivityItemSource {

	let item: Any
	let subject: String?
	let metadata: LPLinkMetadata?

	init(item: Any, subject: String?, metadata: LPLinkMetadata?) {
		self.item = item
		self.subject = subject
		self.metadata = metadata
	}

	func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
		return item
	}

	func activityViewController(
		_ activityViewController: UIActivityViewController,
		itemForActivityType activityType: UIActivity.ActivityType?
	) -> Any? {
		return item
	}

	func activityViewController(
		_ activityViewController: UIActivityViewController,
		subjectForActivityType activityType: UIActivity.ActivityType?
	) -> String {
		return subject ?? ""
	}

	func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
		return metadata
	}
}
