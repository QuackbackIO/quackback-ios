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
            JSBridge.shownCommand(false),
        ])
    }

    func testShownWaitsForReadyThenRunsImmediately() {
        var s = WidgetSession(locale: nil)
        XCTAssertEqual(s.setShown(true), [])
        XCTAssertEqual(s.ready(), [JSBridge.shownCommand(true)])
        XCTAssertEqual(s.setShown(false), [JSBridge.shownCommand(false)])
    }

    func testMetadataBeforeReadyIsMergedIntoOneCommand() {
        var s = WidgetSession(locale: nil)
        _ = s.updateMetadata(["plan": "pro", "stale": "x"])
        _ = s.updateMetadata(["team": "core", "stale": nil])
        XCTAssertEqual(s.ready(), [JSBridge.metadataCommand(["plan": "pro", "team": "core"]), JSBridge.shownCommand(false)])
    }

    func testOnlyLatestIdentifyAndOpenWait() {
        var s = WidgetSession(locale: nil)
        _ = s.identify(identify)
        _ = s.identify(JSBridge.logoutCommand())
        _ = s.open(JSBridge.openCommand())
        _ = s.open(openNewPost)
        XCTAssertEqual(s.ready(), [JSBridge.logoutCommand(), openNewPost, JSBridge.shownCommand(false)])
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
            JSBridge.shownCommand(false),
        ])
    }

    func testPreloadedHiddenWidgetIsToldItIsHidden() {
        var s = WidgetSession(locale: nil)
        XCTAssertEqual(s.ready(), [JSBridge.shownCommand(false)])
    }

    func testFailedReloadKeepsTheReadyPageAndSendsWhatWaited() {
        var s = WidgetSession(locale: nil)
        _ = s.ready()
        s.pageWillLoad()
        _ = s.open(openNewPost)
        XCTAssertEqual(s.loadFailed(), [openNewPost, JSBridge.shownCommand(false)])
        XCTAssertTrue(s.isReady)
    }

    func testFailedFirstLoadHasNoPageAndKeepsCommandsWaiting() {
        var s = WidgetSession(locale: nil)
        s.pageWillLoad()
        _ = s.identify(identify)
        XCTAssertNil(s.loadFailed())
        XCTAssertFalse(s.isReady)
        s.pageWillLoad()
        XCTAssertEqual(s.ready(), [identify, JSBridge.shownCommand(false)])
    }
}
