//
// © 2026-present https://github.com/cengiz-pz
//
// ShareMetadataTests.swift
// share_plugin_tests
//
// Unit tests for the iOS share sheet header metadata built by Share.swift:
// the header title, link URL and preview image (LPLinkMetadata), and the
// subject supplied to UIActivityViewController through ShareItemSource.
//

import LinkPresentation
@testable import share_plugin
import XCTest

// MARK: - Share sheet header metadata tests ---------------------------------------

/// Tests for the header metadata (title, link URL, preview image) and the subject
/// supplied to `UIActivityViewController` through `ShareItemSource`.
@available(iOS 16.0, *)
final class ShareMetadataTests: XCTestCase {

	private var tempFiles: [URL] = []

	override func tearDown() {
		tempFiles.forEach { try? FileManager.default.removeItem(at: $0) }
		tempFiles.removeAll()
		super.tearDown()
	}

	// MARK: headerTitle

	func testHeaderTitle_PrefersTitle() {
		XCTAssertEqual(ShareFixtures.fullText().headerTitle, ShareTestData.title)
	}

	func testHeaderTitle_FallsBackToSubject() {
		let share = Share(title: "", subject: ShareTestData.subject, content: ShareTestData.content)
		XCTAssertEqual(share.headerTitle, ShareTestData.subject)
	}

	func testHeaderTitle_NilWhenNoTitleOrSubject() {
		XCTAssertNil(ShareFixtures.text().headerTitle)
	}

	// MARK: parsedLinkUrl

	func testParsedLinkUrl_ValidHttps() {
		XCTAssertEqual(Share(linkUrl: ShareTestData.linkUrl).parsedLinkUrl?.absoluteString,
						ShareTestData.linkUrl)
	}

	func testParsedLinkUrl_TrimsWhitespace() {
		XCTAssertEqual(Share(linkUrl: "  \(ShareTestData.linkUrl)\n").parsedLinkUrl?.absoluteString,
						ShareTestData.linkUrl)
	}

	func testParsedLinkUrl_RejectsNonHttpSchemes() {
		XCTAssertNil(Share(linkUrl: "file:///tmp/a.txt").parsedLinkUrl)
		XCTAssertNil(Share(linkUrl: "mailto:a@b.c").parsedLinkUrl)
	}

	func testParsedLinkUrl_RejectsEmptyAndGarbage() {
		XCTAssertNil(Share(linkUrl: "").parsedLinkUrl)
		XCTAssertNil(Share(linkUrl: "not a url").parsedLinkUrl)
		XCTAssertNil(Share().parsedLinkUrl)
	}

	// MARK: buildLinkMetadata

	func testBuildLinkMetadata_NothingToCustomize_ReturnsNil() {
		let share = ShareFixtures.text()
		XCTAssertNil(share.buildLinkMetadata(items: share.buildItemsToShare()))
	}

	func testBuildLinkMetadata_TitleOnly_SetsTitle() {
		let share = ShareFixtures.fullText()
		let metadata = share.buildLinkMetadata(items: share.buildItemsToShare())
		XCTAssertEqual(metadata?.title, ShareTestData.title)
		XCTAssertNil(metadata?.originalURL)
		XCTAssertNil(metadata?.imageProvider)
	}

	func testBuildLinkMetadata_LinkUrl_SetsUrls() {
		let share = Share(content: ShareTestData.content, linkUrl: ShareTestData.linkUrl)
		let metadata = share.buildLinkMetadata(items: share.buildItemsToShare())
		XCTAssertEqual(metadata?.originalURL?.absoluteString, ShareTestData.linkUrl)
		XCTAssertEqual(metadata?.url?.absoluteString, ShareTestData.linkUrl)
	}

	func testBuildLinkMetadata_PreviewImage_SetsImageAndIconProviders() throws {
		let imageURL = try TempFileFixtures.makeImage()
		tempFiles.append(imageURL)

		let share = Share(title: ShareTestData.title,
						content: ShareTestData.content,
						previewImagePath: "file://\(imageURL.path)")
		let metadata = share.buildLinkMetadata(items: share.buildItemsToShare())

		XCTAssertNotNil(metadata?.imageProvider)
		XCTAssertNotNil(metadata?.iconProvider)
	}

	func testBuildLinkMetadata_MissingPreviewImage_IsIgnored() {
		let share = Share(content: ShareTestData.content,
						previewImagePath: "/nonexistent/\(UUID().uuidString).png")
		XCTAssertNil(share.loadPreviewImage())
		XCTAssertNil(share.buildLinkMetadata(items: share.buildItemsToShare()))
	}

	func testBuildLinkMetadata_SharedImage_UsedAsHeaderImageFallback() throws {
		let imageURL = try TempFileFixtures.makeImage()
		tempFiles.append(imageURL)

		let share = Share(title: ShareTestData.title,
						filePath: imageURL.path,
						mimeType: ShareTestData.imageMime)
		let metadata = share.buildLinkMetadata(items: share.buildItemsToShare())

		XCTAssertNotNil(metadata?.imageProvider)
	}

	func testBuildLinkMetadata_FetchedMetadata_TitleOverriddenAndImageKept() {
		let fetched = LPLinkMetadata()
		fetched.title = "Fetched title"
		fetched.imageProvider = NSItemProvider(object: UIImage())

		let share = Share(title: ShareTestData.title,
						content: ShareTestData.content,
						linkUrl: ShareTestData.linkUrl)
		let metadata = share.buildLinkMetadata(items: share.buildItemsToShare(), fetched: fetched)

		XCTAssertEqual(metadata?.title, ShareTestData.title)
		XCTAssertNotNil(metadata?.imageProvider)
		XCTAssertEqual(metadata?.originalURL?.absoluteString, ShareTestData.linkUrl)
	}

	func testBuildLinkMetadata_FetchedMetadata_KeepsFetchedTitleWhenNoneGiven() {
		let fetched = LPLinkMetadata()
		fetched.title = "Fetched title"

		let share = Share(content: ShareTestData.content, linkUrl: ShareTestData.linkUrl)
		let metadata = share.buildLinkMetadata(items: share.buildItemsToShare(), fetched: fetched)

		XCTAssertEqual(metadata?.title, "Fetched title")
	}

	// MARK: buildActivityItems / ShareItemSource

	func testBuildItemsToShare_LinkAndPreview_AreNotShared() throws {
		let imageURL = try TempFileFixtures.makeImage()
		tempFiles.append(imageURL)

		let share = Share(content: ShareTestData.content,
						linkUrl: ShareTestData.linkUrl,
						previewImagePath: imageURL.path)
		let items = share.buildItemsToShare()

		XCTAssertEqual(items.count, 1)
		XCTAssertEqual(items.first as? String, ShareTestData.content)
	}

	func testBuildActivityItems_OnlyFirstItemCarriesMetadata() throws {
		let fileURL = try TempFileFixtures.makeText()
		tempFiles.append(fileURL)

		let share = Share(title: ShareTestData.title,
						subject: ShareTestData.subject,
						content: ShareTestData.content,
						filePath: fileURL.path,
						mimeType: ShareTestData.plainMime)
		let items = share.buildItemsToShare()
		let metadata = share.buildLinkMetadata(items: items)
		let sources = share.buildActivityItems(from: items, metadata: metadata)
			.compactMap { $0 as? ShareItemSource }

		XCTAssertEqual(sources.count, 2)
		XCTAssertTrue(sources[0].metadata === metadata)
		XCTAssertNil(sources[1].metadata)
		XCTAssertTrue(sources.allSatisfy { $0.subject == ShareTestData.subject })
	}

	func testShareItemSource_ProvidesItemSubjectAndMetadata() {
		let metadata = LPLinkMetadata()
		let source = ShareItemSource(item: ShareTestData.content as NSString,
									subject: ShareTestData.subject,
									metadata: metadata)
		let activityVC = UIActivityViewController(activityItems: [], applicationActivities: nil)

		XCTAssertEqual(source.activityViewControllerPlaceholderItem(activityVC) as? String,
						ShareTestData.content)
		XCTAssertEqual(source.activityViewController(activityVC, itemForActivityType: .mail) as? String,
						ShareTestData.content)
		XCTAssertEqual(source.activityViewController(activityVC, subjectForActivityType: .mail),
						ShareTestData.subject)
		XCTAssertTrue(source.activityViewControllerLinkMetadata(activityVC) === metadata)
	}

	func testShareItemSource_NilSubject_ReturnsEmptyString() {
		let source = ShareItemSource(item: "x" as NSString, subject: nil, metadata: nil)
		let activityVC = UIActivityViewController(activityItems: [], applicationActivities: nil)

		XCTAssertEqual(source.activityViewController(activityVC, subjectForActivityType: nil), "")
		XCTAssertNil(source.activityViewControllerLinkMetadata(activityVC))
	}
}
