import Foundation

/// What the SDK has to tell the widget, and when.
///
/// Mirrors the web SDK: an identify (or logout) waits until the widget is
/// ready and is sent once, since the widget keeps its own session across
/// reloads. Locale and metadata are state, sent again on every `ready`, so a
/// reloaded page gets them back. Only the latest `open` waits. Each method
/// returns the commands to run now, in order.
struct WidgetSession {
    let locale: String?
    private(set) var metadata: [String: String] = [:]
    private(set) var isReady = false
    private var pendingIdentify: String?
    private var pendingOpen: String?

    init(locale: String?) { self.locale = locale }

    mutating func identify(_ command: String) -> [String] {
        if isReady { return [command] }
        pendingIdentify = command
        return []
    }

    mutating func updateMetadata(_ patch: [String: String?]) -> [String] {
        metadata = JSBridge.mergeMetadata(metadata, patch)
        return isReady ? [JSBridge.metadataCommand(metadata)] : []
    }

    mutating func open(_ command: String) -> [String] {
        if isReady { return [command] }
        pendingOpen = command
        return []
    }

    /// The widget sent `ready`.
    mutating func ready() -> [String] {
        isReady = true
        var commands: [String] = []
        if let c = pendingIdentify { commands.append(c); pendingIdentify = nil }
        if let l = locale { commands.append(JSBridge.localeCommand(l)) }
        if !metadata.isEmpty { commands.append(JSBridge.metadataCommand(metadata)) }
        if let c = pendingOpen { commands.append(c); pendingOpen = nil }
        return commands
    }

    /// The page is (re)loading: hold commands until the next `ready`.
    mutating func pageWillLoad() { isReady = false }
}
