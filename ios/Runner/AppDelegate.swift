import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // FlutterAppDelegate forwards notification-center callbacks to plugins,
    // but only once it IS the delegate. Without this, flutter_local_notifications
    // cannot show the reminder that arrives while the game is open, and a tap
    // on one never reaches NotificationService.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // PushService.openSystemSettings: the way back for somebody who declined
    // notifications, since iOS never asks twice. Android answers this channel
    // in MainActivity; without it here, "Remind me" did nothing on iOS.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PourfectNotificationSettings") {
      FlutterMethodChannel(
        name: "pourfect/notification_settings",
        binaryMessenger: registrar.messenger()
      ).setMethodCallHandler { call, result in
        guard call.method == "open" else {
          result(FlutterMethodNotImplemented)
          return
        }
        let target: String
        if #available(iOS 16.0, *) {
          target = UIApplication.openNotificationSettingsURLString
        } else {
          target = UIApplication.openSettingsURLString
        }
        guard let url = URL(string: target) else {
          result(false)
          return
        }
        UIApplication.shared.open(url) { opened in result(opened) }
      }
    }
  }
}
