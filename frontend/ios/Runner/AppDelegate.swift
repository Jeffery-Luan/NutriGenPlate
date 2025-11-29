import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let share = Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") as Any
    let update = Bundle.main.object(forInfoDictionaryKey: "NSHealthUpdateUsageDescription") as Any
    print("DEBUG NSHealthShareUsageDescription =", share)
    print("DEBUG NSHealthUpdateUsageDescription =", update)
      
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
