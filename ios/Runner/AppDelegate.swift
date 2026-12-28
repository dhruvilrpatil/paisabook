import Flutter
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
    registerStoreProtection(engineBridge.applicationRegistrar.messenger())
  }

  /// Keeps a ledger folder out of backups and encrypted until first unlock.
  private func registerStoreProtection(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "app.paisabook/store_protection", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "protect", let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        var url = URL(fileURLWithPath: path, isDirectory: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
        try FileManager.default.setAttributes(
          [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
          ofItemAtPath: path)
        result(nil)
      } catch {
        result(FlutterError(code: "protection-failed", message: nil, details: nil))
      }
    }
  }
}
