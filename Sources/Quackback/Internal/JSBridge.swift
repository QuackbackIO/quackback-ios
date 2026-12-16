import Foundation

enum JSBridge {
    struct ParsedEvent { let event: QuackbackEvent; let data: [String: Any] }

    static func localeCommand(_ locale: String) -> String {
        "window.postMessage({type:'quackback:locale',data:\(jsonString(locale))},'*');"
    }

    static func identifyCommand(ssoToken: String) -> String {
        "window.postMessage({type:'quackback:identify',data:\(json(["ssoToken": ssoToken]))},'*');"
    }

    static func identifyAnonymousCommand() -> String {
        "window.postMessage({type:'quackback:identify',data:{\"anonymous\":true}},'*');"
    }

    static func openCommand(view: OpenView? = nil, title: String? = nil, board: String? = nil) -> String {
        var p: [String: String] = [:]
        if let v = view { p["view"] = v.rawValue }
        if let t = title { p["title"] = t }
        if let b = board { p["board"] = b }
        if p.isEmpty { return "window.postMessage({type:'quackback:open'},'*');" }
        return "window.postMessage({type:'quackback:open',data:\(json(p))},'*');"
    }

    static func shownCommand(_ shown: Bool) -> String {
        "window.postMessage({type:'quackback:shown',data:\(shown)},'*');"
    }

    static func logoutCommand() -> String { "window.postMessage({type:'quackback:identify',data:null},'*');" }

    /// The widget replaces its whole metadata map with each message, so this
    /// always carries the full, already merged map.
    static func metadataCommand(_ metadata: [String: String]) -> String {
        "window.postMessage({type:'quackback:metadata',data:\(json(metadata))},'*');"
    }

    /// Apply a metadata patch: a `nil` value removes the key.
    static func mergeMetadata(_ current: [String: String], _ patch: [String: String?]) -> [String: String] {
        var next = current
        for (k, v) in patch {
            if let v { next[k] = v } else { next.removeValue(forKey: k) }
        }
        return next
    }

    /// Parse a message from the native bridge. The widget dispatches its
    /// message type without the `quackback:` prefix, plus the full message.
    /// Widget events arrive as `event` with `name` and `payload`; identify
    /// results arrive as `identify-result`.
    static func parseEvent(_ jsonString: String) -> ParsedEvent? {
        guard let data = jsonString.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = obj["event"] as? String else { return nil }
        let message = obj["data"] as? [String: Any] ?? [:]

        switch name {
        case "event":
            guard let inner = message["name"] as? String,
                  let event = QuackbackEvent(rawValue: inner) else { return nil }
            return ParsedEvent(event: event, data: message["payload"] as? [String: Any] ?? [:])
        case "identify-result":
            let success = message["success"] as? Bool ?? false
            let user = message["user"] as? [String: Any]
            var payload: [String: Any] = [
                "success": success,
                "anonymous": success && user == nil,
            ]
            if let user { payload["user"] = user }
            if let error = message["error"] as? String { payload["error"] = error }
            return ParsedEvent(event: .identify, data: payload)
        case "ready", "close", "navigate":
            var payload = message
            payload.removeValue(forKey: "type")
            return ParsedEvent(event: QuackbackEvent(rawValue: name)!, data: payload)
        default:
            return nil
        }
    }

    static var bridgeScript: String {
        """
        (function(){
          var dispatch=function(e,d){
            var m=JSON.stringify({event:e,data:d});
            window.webkit.messageHandlers.quackback.postMessage(m);
          };
          window.__quackbackNative={dispatch:dispatch};
        })();
        """
    }

    private static func json(_ dict: [String: String]) -> String {
        let d = try! JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys])
        return String(data: d, encoding: .utf8)!
    }

    private static func jsonString(_ value: String) -> String {
        let d = try! JSONSerialization.data(withJSONObject: [value], options: [])
        let s = String(data: d, encoding: .utf8)!
        return String(s.dropFirst().dropLast())
    }
}
