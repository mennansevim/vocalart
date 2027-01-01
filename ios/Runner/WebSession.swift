import AuthenticationServices
import Flutter
import UIKit

/// A web page over the app that closes by itself when it is sent to the app's
/// own link (Google's consent for the choir's Drive). The Google account
/// signed in to Safari is offered there, so no password is typed.
final class WebSession: NSObject, ASWebAuthenticationPresentationContextProviding {
  private var session: ASWebAuthenticationSession?

  static func register(with registrar: FlutterPluginRegistrar) {
    let web = WebSession()
    let channel = FlutterMethodChannel(
      name: "vocalart/web_session", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "open", let args = call.arguments as? [String: String],
            let url = args["url"].flatMap(URL.init(string:)), let scheme = args["scheme"] else {
        result(FlutterMethodNotImplemented)
        return
      }
      web.open(url, scheme: scheme, result: result)
    }
  }

  /// Answers with the link the page ended on, or nil when it was closed by hand.
  private func open(_ url: URL, scheme: String, result: @escaping FlutterResult) {
    guard session == nil else {
      result(FlutterError(code: "busy", message: "A page is open already", details: nil))
      return
    }
    // A session that cannot start may still call its handler: answer once.
    var answered = false
    let answer: (Any?) -> Void = { [weak self] value in
      guard !answered else { return }
      answered = true
      self?.session = nil
      result(value)
    }
    let next = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) { link, error in
      if let link {
        answer(link.absoluteString)
      } else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
        answer(nil)
      } else {
        answer(FlutterError(
          code: "web_session", message: error?.localizedDescription, details: nil))
      }
    }
    next.presentationContextProvider = self
    session = next
    if !next.start() {
      answer(FlutterError(code: "web_session", message: "Could not start", details: nil))
    }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
    return windows.first(where: \.isKeyWindow) ?? windows.first ?? ASPresentationAnchor()
  }
}
