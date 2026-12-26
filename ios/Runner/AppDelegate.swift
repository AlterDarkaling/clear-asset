import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  static let privacyEnabledKey = "clearasset_secure_screen_enabled"
  private var privacyChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    Self.excludeDatabaseFilesFromBackup()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ClearAssetPrivacyChannel") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "com.clearasset.app/privacy",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "setSecureScreen" {
        let args = call.arguments as? [String: Any]
        let enabled = args?["enabled"] as? Bool ?? false
        UserDefaults.standard.set(enabled, forKey: Self.privacyEnabledKey)
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    privacyChannel = channel
  }

  /// Ensures local SQLite asset databases in `Documents/` are never uploaded
  /// to iCloud Backup, preserving ClearAsset's 100% local-only guarantee.
  static func excludeDatabaseFilesFromBackup() {
    let fm = FileManager.default
    guard let docsDir = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
      return
    }
    guard let entries = try? fm.contentsOfDirectory(
      at: docsDir,
      includingPropertiesForKeys: nil
    ) else {
      return
    }
    for var url in entries where url.lastPathComponent.hasPrefix("clear_asset") {
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try? url.setResourceValues(values)
    }
  }
}
