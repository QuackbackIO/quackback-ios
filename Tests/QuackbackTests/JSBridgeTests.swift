import XCTest
@testable import Quackback

final class JSBridgeTests: XCTestCase {
    // MARK: - Commands

    func testIdentifySSO() {
        let js = JSBridge.identifyCommand(ssoToken: "tok123")
        XCTAssertEqual(js, #"window.postMessage({type:'quackback:identify',data:{"ssoToken":"tok123"}},'*');"#)
    }
    func testIdentifyAnonymousCommand() {
        XCTAssertEqual(JSBridge.identifyAnonymousCommand(), #"window.postMessage({type:'quackback:identify',data:{"anonymous":true}},'*');"#)
    }
    func testLogout() { XCTAssertEqual(JSBridge.logoutCommand(), "window.postMessage({type:'quackback:identify',data:null},'*');") }
    func testLocaleIsEscaped() {
        XCTAssertEqual(JSBridge.localeCommand("fr"), #"window.postMessage({type:'quackback:locale',data:"fr"},'*');"#)
        let js = JSBridge.localeCommand(#"fr"},'*');alert(1);//"#)
        XCTAssertTrue(js.contains(#"data:"fr\"},"#))
    }
    func testOpenEmpty() {
        XCTAssertEqual(JSBridge.openCommand(), "window.postMessage({type:'quackback:open'},'*');")
    }
    func testOpenNewPost() {
        let js = JSBridge.openCommand(view: .newPost, title: "Crash", board: "bugs")
        XCTAssertEqual(js, #"window.postMessage({type:'quackback:open',data:{"board":"bugs","title":"Crash","view":"new-post"}},'*');"#)
    }
    func testOpenChangelog() {
        XCTAssertTrue(JSBridge.openCommand(view: .changelog).contains(#""view":"changelog""#))
    }

    // MARK: - Metadata

    func testMetadataCommandCarriesFullMap() {
        let js = JSBridge.metadataCommand(["plan": "pro", "version": "2.4.1"])
        XCTAssertEqual(js, #"window.postMessage({type:'quackback:metadata',data:{"plan":"pro","version":"2.4.1"}},'*');"#)
    }
    func testMergeMetadataKeepsEarlierKeys() {
        let a = JSBridge.mergeMetadata([:], ["plan": "pro"])
        let b = JSBridge.mergeMetadata(a, ["team": "core"])
        XCTAssertEqual(b, ["plan": "pro", "team": "core"])
    }
    func testMergeMetadataNilRemovesKey() {
        let b = JSBridge.mergeMetadata(["plan": "pro", "team": "core"], ["plan": nil])
        XCTAssertEqual(b, ["team": "core"])
    }

    // MARK: - Parsing (fixtures are what the widget dispatches today)

    func testParseVoteEvent() {
        let json = #"{"event":"event","data":{"type":"quackback:event","name":"vote","payload":{"postId":"post_abc","voted":true,"voteCount":333}}}"#
        let p = JSBridge.parseEvent(json)!
        XCTAssertEqual(p.event, .vote)
        XCTAssertEqual(p.data["postId"] as? String, "post_abc")
        XCTAssertEqual(p.data["voted"] as? Bool, true)
        XCTAssertEqual(p.data["voteCount"] as? Int, 333)
    }
    func testParsePostCreatedEvent() {
        let json = #"{"event":"event","data":{"type":"quackback:event","name":"post:created","payload":{"id":"post_xyz","title":"Dark mode","board":{"id":"board_1","name":"Ideas","slug":"ideas"},"statusId":null}}}"#
        let p = JSBridge.parseEvent(json)!
        XCTAssertEqual(p.event, .postCreated)
        XCTAssertEqual(p.data["title"] as? String, "Dark mode")
        XCTAssertEqual((p.data["board"] as? [String: Any])?["slug"] as? String, "ideas")
    }
    func testParseCommentCreatedEvent() {
        let json = #"{"event":"event","data":{"type":"quackback:event","name":"comment:created","payload":{"postId":"p","commentId":"c","parentId":null}}}"#
        XCTAssertEqual(JSBridge.parseEvent(json)!.event, .commentCreated)
    }
    func testParseEmailSubmittedEvent() {
        let json = #"{"event":"event","data":{"type":"quackback:event","name":"email-submitted","payload":{"email":"a@b.c"}}}"#
        let p = JSBridge.parseEvent(json)!
        XCTAssertEqual(p.event, .emailSubmitted)
        XCTAssertEqual(p.data["email"] as? String, "a@b.c")
    }
    func testParseUnknownWidgetEventIsDropped() {
        XCTAssertNil(JSBridge.parseEvent(#"{"event":"event","data":{"type":"quackback:event","name":"something-new","payload":{}}}"#))
    }
    func testParseIdentifySuccess() {
        let json = #"{"event":"identify-result","data":{"type":"quackback:identify-result","success":true,"user":{"id":"u","email":"a@b.c","name":"A"}}}"#
        let p = JSBridge.parseEvent(json)!
        XCTAssertEqual(p.event, .identify)
        XCTAssertEqual(p.data["success"] as? Bool, true)
        XCTAssertEqual(p.data["anonymous"] as? Bool, false)
        XCTAssertEqual((p.data["user"] as? [String: Any])?["email"] as? String, "a@b.c")
    }
    func testParseIdentifyFailure() {
        let json = #"{"event":"identify-result","data":{"type":"quackback:identify-result","success":false,"error":"TOKEN_INVALID"}}"#
        let p = JSBridge.parseEvent(json)!
        XCTAssertEqual(p.event, .identify)
        XCTAssertEqual(p.data["success"] as? Bool, false)
        XCTAssertEqual(p.data["error"] as? String, "TOKEN_INVALID")
        XCTAssertNil(p.data["user"])
    }
    func testParseIdentifyAnonymousOrLogout() {
        let json = #"{"event":"identify-result","data":{"type":"quackback:identify-result","success":true,"user":null}}"#
        let p = JSBridge.parseEvent(json)!
        XCTAssertEqual(p.data["anonymous"] as? Bool, true)
    }
    func testParseReady() {
        XCTAssertEqual(JSBridge.parseEvent(#"{"event":"ready","data":{"type":"quackback:ready"}}"#)!.event, .ready)
    }
    func testParseClose() {
        XCTAssertEqual(JSBridge.parseEvent(#"{"event":"close","data":{"type":"quackback:close"}}"#)!.event, .close)
    }
    func testParseNavigateCarriesURL() {
        let p = JSBridge.parseEvent(#"{"event":"navigate","data":{"type":"quackback:navigate","url":"https://x.com/b/p"}}"#)!
        XCTAssertEqual(p.event, .navigate)
        XCTAssertEqual(p.data["url"] as? String, "https://x.com/b/p")
        XCTAssertNil(p.data["type"])
    }
    func testParseIgnoresOtherWidgetMessages() {
        for name in ["unread", "expand", "auth-change", "vote", "submit"] {
            XCTAssertNil(JSBridge.parseEvent(#"{"event":"\#(name)","data":{"type":"quackback:\#(name)"}}"#), name)
        }
    }
    func testParseInvalid() {
        XCTAssertNil(JSBridge.parseEvent("bad"))
        XCTAssertNil(JSBridge.parseEvent(""))
        XCTAssertNil(JSBridge.parseEvent("{}"))
    }

    func testBridgeScriptContainsDispatch() {
        XCTAssertTrue(JSBridge.bridgeScript.contains("__quackbackNative"))
        XCTAssertTrue(JSBridge.bridgeScript.contains("messageHandlers.quackback"))
    }
}
