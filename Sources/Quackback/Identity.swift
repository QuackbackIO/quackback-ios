import Foundation

/// The identity to pass to `Quackback.configure(_:identity:)` so the widget
/// can associate activity with the current user at setup time.
///
/// Equivalent to calling `Quackback.identify(ssoToken:)` immediately after configure.
/// Omit the `identity` parameter entirely for anonymous sessions: the widget
/// starts anonymous by default.
public enum Identity {
    /// Identify the current user with a JWT signed by your backend with the
    /// widget secret (HS256, with `sub`, `email` and `exp` claims).
    case ssoToken(String)
}
