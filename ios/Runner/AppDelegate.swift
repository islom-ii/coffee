import CommonCrypto
import LocalAuthentication
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let kitchen = KitchenDiscovery()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    engineBridge.applicationRegistrar.register(FoodPointMapFactory(messenger), withId: "foodpoint/map")
    FoodPointMaps.connect(messenger)
    FlutterMethodChannel(name: "foodpoint/local", binaryMessenger: engineBridge.applicationRegistrar.messenger())
      .setMethodCallHandler { call, result in
        if call.method == "findKitchen" {
          self.kitchen.find(result)
          return
        }
        if call.method == "owner" {
          let context = LAContext()
          context.evaluatePolicy(.deviceOwnerAuthentication,
            localizedReason: "Подтвердите настройку профиля FoodPoint") { ok, _ in
              DispatchQueue.main.async { result(ok) }
          }
          return
        }
        guard call.method == "derive", let args = call.arguments as? [String: String],
              let password = args["password"], let salt = args["salt"] else {
          result(FlutterMethodNotImplemented)
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          var bytes = [UInt8](repeating: 0, count: 32)
          let status = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
            password, password.utf8.count, Array(salt.utf8), salt.utf8.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600000, &bytes, 32)
          let encoded = Data(bytes).base64EncodedString()
          DispatchQueue.main.async { result(status == kCCSuccess ? encoded : nil) }
        }
      }
  }
}

private final class KitchenDiscovery: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
  private let browser = NetServiceBrowser()
  private var services = [NetService]()
  private var results = [FlutterResult]()
  private var timeout: Timer?

  func find(_ result: @escaping FlutterResult) {
    results.append(result)
    if results.count > 1 { return }
    browser.delegate = self
    browser.searchForServices(ofType: "_foodpoint._tcp.", inDomain: "local.")
    timeout = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in
      self?.finish(nil)
    }
  }
  private func finish(_ ip: String?) {
    timeout?.invalidate()
    browser.stop()
    services.forEach { $0.stop() }
    services.removeAll()
    let callbacks = results
    results.removeAll()
    callbacks.forEach { $0(ip) }
  }
  func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
    services.append(service)
    service.delegate = self
    service.resolve(withTimeout: 3)
  }
  func netServiceDidResolveAddress(_ service: NetService) {
    guard service.port == 8792 else { return }
    for raw in service.addresses ?? [] {
      let ip = raw.withUnsafeBytes { bytes -> String? in
        guard let ptr = bytes.baseAddress?.assumingMemoryBound(to: sockaddr.self),
              ptr.pointee.sa_family == sa_family_t(AF_INET) else { return nil }
        var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        guard getnameinfo(ptr, socklen_t(raw.count), &buffer, socklen_t(buffer.count), nil, 0, NI_NUMERICHOST) == 0 else { return nil }
        return String(cString: buffer)
      }
      if let ip, !ip.hasPrefix("127.") { finish(ip); return }
    }
  }
}
