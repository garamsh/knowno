import AuthenticationServices
import Flutter
import PDFKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AppleSignInButton") {
      registrar.register(
        AppleSignInButtonFactory(messenger: registrar.messenger()),
        withId: AppleSignInButtonFactory.viewType)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PdfDrawing") {
      PdfDrawing.register(with: registrar)
    }
  }
}

/// Makes the sign-in screen's Apple button: the system's `ASAuthorizationAppleIDButton`.
final class AppleSignInButtonFactory: NSObject, FlutterPlatformViewFactory {
  static let viewType = "app.knowno/apple-sign-in-button"

  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?
  ) -> FlutterPlatformView {
    AppleSignInButtonView(frame: frame, viewId: viewId, arguments: args, messenger: messenger)
  }
}

/// The button, type continue, white when `dark` is set and black otherwise, with the radius
/// Dart sends; a tap calls `pressed` on the channel named for the view.
final class AppleSignInButtonView: NSObject, FlutterPlatformView {
  private let button: ASAuthorizationAppleIDButton
  private let channel: FlutterMethodChannel

  init(frame: CGRect, viewId: Int64, arguments args: Any?, messenger: FlutterBinaryMessenger) {
    let params = args as? [String: Any]
    let dark = params?["dark"] as? Bool ?? false
    button = ASAuthorizationAppleIDButton(
      authorizationButtonType: .continue,
      authorizationButtonStyle: dark ? .white : .black)
    button.frame = frame
    button.cornerRadius = CGFloat(params?["radius"] as? Double ?? 24)
    channel = FlutterMethodChannel(
      name: "\(AppleSignInButtonFactory.viewType)/\(viewId)", binaryMessenger: messenger)
    super.init()
    button.addTarget(self, action: #selector(pressed), for: .touchUpInside)
  }

  func view() -> UIView { button }

  @objc private func pressed() {
    channel.invokeMethod("pressed", arguments: nil)
  }
}

/// Draws the pages of PDF files as JPEG for Dart, off the main thread and one at a time. A
/// failure is a code alone: "password" for a file that asks for one, "unreadable" for one that
/// cannot be opened, and "page" for a page that cannot be drawn. A file closed is deleted where it
/// is the picker's copy of it, in the temporary directory.
final class PdfDrawing: NSObject, FlutterPlugin {
  private static let jpegQuality = 0.85

  private let queue = DispatchQueue(label: "app.knowno.pdf", qos: .userInitiated)

  /// The files open, by the number Dart knows each by; touched on `queue` alone.
  private var open: [Int: PDFDocument] = [:]
  private var next = 0

  static func register(with registrar: FlutterPluginRegistrar) {
    registrar.addMethodCallDelegate(
      PdfDrawing(),
      channel: FlutterMethodChannel(
        name: "app.knowno/pdf", binaryMessenger: registrar.messenger()))
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    queue.async {
      let answer: Any? = autoreleasepool {
        switch call.method {
        case "open":
          return self.open(path: arguments?["path"] as? String ?? "")
        case "draw":
          return self.draw(
            file: arguments?["file"] as? Int ?? 0,
            page: arguments?["page"] as? Int ?? 0,
            longSide: arguments?["longSide"] as? Int ?? 1)
        case "close":
          self.close(self.open.removeValue(forKey: call.arguments as? Int ?? 0))
          return nil
        default:
          return FlutterMethodNotImplemented
        }
      }
      DispatchQueue.main.async { result(answer) }
    }
  }

  private func open(path: String) -> Any {
    guard let file = PDFDocument(url: URL(fileURLWithPath: path)) else {
      return Self.failed("unreadable")
    }
    // A file encrypted without a password to open it is not locked.
    if file.isLocked { return Self.failed("password") }
    if file.pageCount == 0 { return Self.failed("unreadable") }
    next += 1
    open[next] = file
    return ["file": next, "pages": file.pageCount]
  }

  private func close(_ file: PDFDocument?) {
    guard let copy = file?.documentURL?.resolvingSymlinksInPath(),
      copy.path.hasPrefix(FileManager.default.temporaryDirectory.resolvingSymlinksInPath().path)
    else { return }
    try? FileManager.default.removeItem(at: copy)
  }

  private func draw(file: Int, page index: Int, longSide: Int) -> Any {
    guard let file = open[file], index < file.pageCount, let page = file.page(at: index) else {
      return Self.failed("page")
    }
    let box = page.bounds(for: .cropBox).size
    guard box.width > 0, box.height > 0 else { return Self.failed("page") }
    let turned = page.rotation % 180 != 0
    let scale = CGFloat(longSide) / max(box.width, box.height)
    let size = CGSize(
      width: max(1, ((turned ? box.height : box.width) * scale).rounded()),
      height: max(1, ((turned ? box.width : box.height) * scale).rounded()))
    // The thumbnail is drawn as the page is turned, with what was written on it.
    let drawn = page.thumbnail(of: size, for: .cropBox)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(
      withCompressionQuality: Self.jpegQuality
    ) { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: size))
      drawn.draw(in: CGRect(origin: .zero, size: size))
    }
    return [
      "jpeg": FlutterStandardTypedData(bytes: jpeg),
      "width": Int(size.width),
      "height": Int(size.height),
    ]
  }

  private static func failed(_ code: String) -> FlutterError {
    FlutterError(code: code, message: nil, details: nil)
  }
}
