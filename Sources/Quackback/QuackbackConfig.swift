import Foundation

public enum QuackbackPosition: Sendable {
    case bottomRight, bottomLeft
}

/// SDK configuration. The widget's colors and light/dark mode come from the
/// instance's widget settings.
public struct QuackbackConfig: Sendable {
    public let instanceUrl: URL
    public let placement: QuackbackPosition
    public let locale: String?

    public init(
        instanceUrl: URL,
        placement: QuackbackPosition = .bottomRight,
        locale: String? = nil
    ) {
        self.instanceUrl = instanceUrl
        self.placement = placement
        self.locale = locale
    }

    public var widgetURL: URL {
        var c = URLComponents(url: instanceUrl, resolvingAgainstBaseURL: false)!
        c.path = "/widget"
        c.queryItems = [
            URLQueryItem(name: "source", value: "native"),
            URLQueryItem(name: "platform", value: "ios"),
        ]
        if let locale = locale {
            c.queryItems?.append(URLQueryItem(name: "locale", value: locale))
        }
        return c.url!
    }
}
