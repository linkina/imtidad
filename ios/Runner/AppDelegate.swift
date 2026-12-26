import Flutter
import StoreKit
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
    let messenger = engineBridge.applicationRegistrar.messenger()
    // Mêmes canaux que MainActivity.kt et InAppReview.kt sur Android.
    FlutterMethodChannel(name: "imtidad/device", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "keepScreenOn":
          UIApplication.shared.isIdleTimerDisabled = args?["on"] as? Bool ?? true
          result(nil)
        case "openAppSettings":
          if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
          }
          result(nil)
        case "share":
          self?.share(args?["text"] as? String ?? "", result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    FlutterMethodChannel(name: "imtidad/review", binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        guard call.method == "ask" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let scene = self?.activeScene else {
          result(FlutterError(code: "review", message: "no active scene", details: nil))
          return
        }
        SKStoreReviewController.requestReview(in: scene)
        result(nil)
      }
  }

  private var activeScene: UIWindowScene? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
  }

  /// Menu de partage du système, au-dessus de l'écran visible.
  private func share(_ text: String, result: FlutterResult) {
    let window = activeScene?.windows.first { $0.isKeyWindow } ?? activeScene?.windows.first
    guard var top = window?.rootViewController else {
      result(FlutterError(code: "share", message: "no window", details: nil))
      return
    }
    while let next = top.presentedViewController { top = next }
    let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
    // Sur iPad, la feuille doit partir d'un point de l'écran.
    sheet.popoverPresentationController?.sourceView = top.view
    sheet.popoverPresentationController?.sourceRect = CGRect(
      x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
    top.present(sheet, animated: true)
    result(true)
  }
}
