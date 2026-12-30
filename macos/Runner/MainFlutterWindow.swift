import Cocoa
import CommonCrypto
import LocalAuthentication
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var restaurant: NetService?
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    FlutterMethodChannel(name: "foodpoint/local", binaryMessenger: flutterViewController.engine.binaryMessenger)
      .setMethodCallHandler { call, result in
        if call.method == "kitchenHome" {
          result(NSHomeDirectory() + "/Library/Application Support/FoodPoint")
          return
        }
        if call.method == "announceKitchen" {
          let service = NetService(domain: "local.", type: "_foodpoint._tcp.", name: "FoodPoint", port: 8792)
          self.restaurant = service
          service.publish()
          result(true)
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
    super.awakeFromNib()
  }
}
