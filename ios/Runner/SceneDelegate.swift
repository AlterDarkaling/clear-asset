import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private var privacyOverlayView: UIVisualEffectView?

  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    guard UserDefaults.standard.bool(forKey: AppDelegate.privacyEnabledKey),
          let window = self.window,
          privacyOverlayView == nil else {
      return
    }
    let effect = UIBlurEffect(style: .systemChromeMaterial)
    let overlay = UIVisualEffectView(effect: effect)
    overlay.frame = window.bounds
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    overlay.isUserInteractionEnabled = false
    window.addSubview(overlay)
    privacyOverlayView = overlay
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    privacyOverlayView?.removeFromSuperview()
    privacyOverlayView = nil
    AppDelegate.excludeDatabaseFilesFromBackup()
  }
}
