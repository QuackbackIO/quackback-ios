import XCTest
@testable import Quackback

final class WidgetSessionTests: XCTestCase {
    let identify = JSBridge.identifyCommand(ssoToken: "tok")
    let openNewPost = JSBridge.openCommand(view: .newPost, title: "T")

    func testNothingRunsBeforeReady() {
        var s = WidgetSession(locale: "fr")
        XCTAssertEqual(s.identify(identify), [])
        XCTAssertEqual(s.updateMetadata(["plan": "pro"]), [])
        XCTAssertEqual(s.open(openNewPost), [])
    }

    func testReadySendsIdentifyThenLocaleThenMetadataThenOpen() {
        var s = WidgetSession(locale: "fr")
        _ = s.open(openNewPost)
        _ = s.updateMetadata(["plan": "pro"])
        _ = s.identify(identify)
        XCTAssertEqual(s.ready(), [
            identify,
            JSBridge.localeCommand("fr"),
            JSBridge.metadataCommand(["plan": "pro"]),
            openNewPost,
        ])
    }

    func testMetadataBeforeReadyIsMergedIntoOneCommand() {
        var s = WidgetSession(locale: nil)
        _ = s.updateMetadata(["plan": "pro", "stale": "x"])
        _ = s.updateMetadata(["team": "core", "stale": nil])
        XCTAssertEqual(s.ready(), [JSBridge.metadataCommand(["plan": "pro", "team": "core"])])
    }

    func testOnlyLatestIdentifyAndOpenWait() {
        var s = WidgetSession(locale: nil)
        _ = s.identify(identify)
        _ = s.identify(JSBridge.logoutCommand())
        _ = s.open(JSBridge.openCommand())
        _ = s.open(openNewPost)
        XCTAssertEqual(s.ready(), [JSBridge.logoutCommand(), openNewPost])
    }

    func testAfterReadyCommandsRunImmediately() {
        var s = WidgetSession(locale: nil)
        _ = s.ready()
        XCTAssertEqual(s.identify(identify), [identify])
        XCTAssertEqual(s.updateMetadata(["a": "1"]), [JSBridge.metadataCommand(["a": "1"])])
        XCTAssertEqual(s.updateMetadata(["b": "2"]), [JSBridge.metadataCommand(["a": "1", "b": "2"])])
        XCTAssertEqual(s.open(openNewPost), [openNewPost])
    }

    func testReloadResendsStateButNotIdentify() {
        var s = WidgetSession(locale: "de")
        _ = s.identify(identify)
        _ = s.updateMetadata(["plan": "pro"])
        _ = s.ready()
        s.pageWillLoad()
        XCTAssertFalse(s.isReady)
        XCTAssertEqual(s.open(openNewPost), [])
        XCTAssertEqual(s.ready(), [
            JSBridge.localeCommand("de"),
            JSBridge.metadataCommand(["plan": "pro"]),
            openNewPost,
        ])
    }

    func testReadyWithNothingPendingSendsNothing() {
        var s = WidgetSession(locale: nil)
        XCTAssertEqual(s.ready(), [])
    }
}
