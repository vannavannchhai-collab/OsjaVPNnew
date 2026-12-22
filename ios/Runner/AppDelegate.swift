import Flutter
import NetworkExtension
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let channelName = "osja_vpn/control"
  private var tunnelManager: NETunnelProviderManager?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "UNAVAILABLE", message: "AppDelegate unavailable", details: nil))
        return
      }
      self.handleCall(call, result: result)
    }
  }

  private var expectedProviderBundleId: String {
    let base = Bundle.main.bundleIdentifier ?? "com.osjavpn.app"
    return "\(base).PacketTunnel"
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getStatus":
      fetchManager { manager in
        self.tunnelManager = manager
        result(self.statusPayload(manager: manager))
      }
    case "getTraffic":
      guard let manager = tunnelManager,
            let session = manager.connection as? NETunnelProviderSession,
            manager.connection.status == .connected else {
        result(["rxBytes": 0, "txBytes": 0, "lastHandshake": 0])
        return
      }
      do {
        try session.sendProviderMessage(Data("stats".utf8)) { data in
          var payload: [String: Any] = ["rxBytes": 0, "txBytes": 0, "lastHandshake": 0]
          if let data = data,
             let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            payload = obj
          }
          DispatchQueue.main.async {
            result(payload)
          }
        }
      } catch {
        result(["rxBytes": 0, "txBytes": 0, "lastHandshake": 0])
      }
    case "pingHost":
      let args = call.arguments as? [String: Any]
      let host = args?["host"] as? String ?? ""
      let portValue = (args?["port"] as? Int) ?? 51820
      tcpPing(host: host, port: UInt16(portValue <= 0 ? 51820 : min(portValue, 65535))) { ms in
        result(ms)
      }
    case "connect":
      let args = call.arguments as? [String: Any]
      guard let config = args?["config"] as? String,
            !config.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        result(FlutterError(code: "INVALID_CONFIG", message: "WireGuard config គ្មានមាតិកា។", details: nil))
        return
      }
      let name = (args?["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "OsjaVPN"
      connect(config: config, name: name, result: result)
    case "disconnect":
      let stopNow = {
        self.tunnelManager?.isOnDemandEnabled = false
        self.tunnelManager?.connection.stopVPNTunnel()
        result(self.statusPayload(manager: self.tunnelManager))
      }
      if tunnelManager != nil {
        stopNow()
      } else {
        fetchManager { _ in stopNow() }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func connect(config: String, name: String, result: @escaping FlutterResult) {
    NETunnelProviderManager.loadAllFromPreferences { managers, loadError in
      if let loadError = loadError {
        result(FlutterError(code: "LOAD_FAILED", message: loadError.localizedDescription, details: nil))
        return
      }

      let manager = managers?.first(where: {
        ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == self.expectedProviderBundleId
      }) ?? NETunnelProviderManager()

      let proto = NETunnelProviderProtocol()
      proto.providerBundleIdentifier = self.expectedProviderBundleId
      proto.serverAddress = self.extractEndpoint(config: config) ?? "0.0.0.0"
      proto.providerConfiguration = [
        "wgQuickConfig": config,
        "tunnelName": name
      ]
      proto.disconnectOnSleep = false

      manager.localizedDescription = name
      manager.protocolConfiguration = proto
      manager.isEnabled = true
      manager.isOnDemandEnabled = false

      manager.saveToPreferences { saveError in
        if let saveError = saveError {
          result(FlutterError(code: "SAVE_FAILED", message: saveError.localizedDescription, details: nil))
          return
        }
        manager.loadFromPreferences { reloadError in
          if let reloadError = reloadError {
            result(FlutterError(code: "RELOAD_FAILED", message: reloadError.localizedDescription, details: nil))
            return
          }
          self.tunnelManager = manager
          do {
            try manager.connection.startVPNTunnel(options: [
              "wgQuickConfig": config as NSObject,
              "tunnelName": name as NSObject
            ])
            result(self.statusPayload(manager: manager))
          } catch {
            result(FlutterError(code: "START_FAILED", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }

  private func fetchManager(completion: @escaping (NETunnelProviderManager?) -> Void) {
    if let existing = tunnelManager {
      existing.loadFromPreferences { _ in
        completion(existing)
      }
      return
    }
    NETunnelProviderManager.loadAllFromPreferences { managers, _ in
      let found = managers?.first(where: {
        ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == self.expectedProviderBundleId
      }) ?? managers?.first
      completion(found)
    }
  }

  private func statusPayload(manager: NETunnelProviderManager?) -> [String: Any] {
    let stateString: String
    switch manager?.connection.status {
    case .connected:
      stateString = "connected"
    case .connecting, .reasserting:
      stateString = "connecting"
    case .disconnecting:
      stateString = "disconnecting"
    default:
      stateString = "disconnected"
    }
    return [
      "state": stateString,
      "name": manager?.localizedDescription ?? "",
      "rxBytes": 0,
      "txBytes": 0,
      "lastHandshake": 0
    ]
  }

  private func tcpPing(host: String, port: UInt16, completion: @escaping (Int?) -> Void) {
    guard !host.isEmpty, let nwPort = NWEndpoint.Port(rawValue: port) else {
      completion(nil)
      return
    }
    let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
    let start = CFAbsoluteTimeGetCurrent()
    var finished = false
    let lock = NSLock()

    let finish: (Int?) -> Void = { value in
      lock.lock()
      defer { lock.unlock() }
      if finished { return }
      finished = true
      connection.stateUpdateHandler = nil
      connection.cancel()
      DispatchQueue.main.async { completion(value) }
    }

    connection.stateUpdateHandler = { state in
      switch state {
      case .ready:
        let ms = Int(((CFAbsoluteTimeGetCurrent() - start) * 1000).rounded())
        finish(max(1, ms))
      case .failed:
        finish(nil)
      default:
        break
      }
    }
    connection.start(queue: DispatchQueue.global(qos: .utility))
    DispatchQueue.global().asyncAfter(deadline: .now() + 2.0) {
      finish(nil)
    }
  }

  private func extractEndpoint(config: String) -> String? {
    for rawLine in config.split(separator: "\n") {
      let line = rawLine.trimmingCharacters(in: .whitespaces)
      guard line.lowercased().hasPrefix("endpoint") else { continue }
      if let eq = line.firstIndex(of: "=") {
        let value = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("[") {
          if let close = value.firstIndex(of: "]") {
            return String(value[value.index(after: value.startIndex)..<close])
          }
        }
        if let colon = value.lastIndex(of: ":") {
          return String(value[..<colon])
        }
        return value
      }
    }
    return nil
  }
}
