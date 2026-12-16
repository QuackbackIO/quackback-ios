import Foundation

/// Events the widget sends to the host app. Raw values are the widget's own event names.
public enum QuackbackEvent: String, Sendable, CaseIterable {
    /// The widget has loaded.
    case ready
    /// The user closed the panel from inside the widget (the panel dismisses automatically).
    case close
    /// The widget asked to open an external link (`url`). The SDK opens it in the browser.
    case navigate
    /// The user voted or unvoted (`postId`, `voted`, `voteCount`).
    case vote
    /// The user posted new feedback (`id`, `title`, `board`, `statusId`).
    case postCreated = "post:created"
    /// The user commented on a post (`postId`, `commentId`, `parentId`).
    case commentCreated = "comment:created"
    /// An anonymous user gave their email in the widget (`email`).
    case emailSubmitted = "email-submitted"
    /// The result of `identify` or `logout` (`success`, `user`, `anonymous`, `error`).
    case identify
}

public struct EventToken: Hashable, Sendable { let id = UUID() }
public typealias EventListener = @Sendable ([String: Any]) -> Void

final class EventEmitter: @unchecked Sendable {
    private let lock = NSLock()
    private var listeners: [QuackbackEvent: [(token: EventToken, handler: EventListener)]] = [:]

    @discardableResult
    func on(_ event: QuackbackEvent, handler: @escaping EventListener) -> EventToken {
        let token = EventToken()
        lock.lock(); listeners[event, default: []].append((token, handler)); lock.unlock()
        return token
    }

    func off(_ token: EventToken) {
        lock.lock()
        for event in listeners.keys { listeners[event]?.removeAll { $0.token == token } }
        lock.unlock()
    }

    func emit(_ event: QuackbackEvent, data: [String: Any]) {
        lock.lock(); let handlers = listeners[event] ?? []; lock.unlock()
        for (_, handler) in handlers { handler(data) }
    }

    func removeAll() { lock.lock(); listeners.removeAll(); lock.unlock() }
}
