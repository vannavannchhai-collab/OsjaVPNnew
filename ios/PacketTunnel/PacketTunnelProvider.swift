import Foundation
import NetworkExtension

final class PacketTunnelProvider: NEPacketTunnelProvider {
    private lazy var adapter: WireGuardAdapter = {
        WireGuardAdapter(with: self, logHandler: { _, message in
            NSLog("[OsjaVPN Tunnel] %@", message)
        })
    }()

    private var tunnelName = "OsjaVPN"

    override func startTunnel(options startOptions: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let providerConfig = (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration
        let optionValues = startOptions as? [String: Any]

        let rawConfig = (optionValues?["wgQuickConfig"] as? String) ?? (providerConfig?["wgQuickConfig"] as? String)
        guard let configText = rawConfig, !configText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completionHandler(TunnelProviderError.missingConfiguration)
            return
        }

        if let name = optionValues?["tunnelName"] as? String, !name.isEmpty {
            tunnelName = name
        } else if let name = providerConfig?["tunnelName"] as? String, !name.isEmpty {
            tunnelName = name
        }

        do {
            let tunnelConfiguration = try WgQuickParser.parse(configText, name: tunnelName)
            adapter.start(tunnelConfiguration: tunnelConfiguration) { error in
                if let error = error {
                    completionHandler(TunnelProviderError.adapter(error.localizedDescription))
                } else {
                    completionHandler(nil)
                }
            }
        } catch {
            completionHandler(error)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        adapter.stop { _ in
            completionHandler()
        }
    }

    override func handleAppMessage(_ data: Data, completionHandler: ((Data?) -> Void)?) {
        let command = String(data: data, encoding: .utf8) ?? ""
        guard command == "stats" else {
            completionHandler?(nil)
            return
        }

        adapter.getRuntimeConfiguration { settings in
            var rxBytes: UInt64 = 0
            var txBytes: UInt64 = 0
            var lastHandshakeMs: Int64 = 0

            if let text = settings {
                for line in text.split(separator: "\n") {
                    let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
                    guard parts.count == 2 else { continue }
                    switch parts[0] {
                    case "rx_bytes":
                        if let v = UInt64(parts[1].trimmingCharacters(in: .whitespaces)) { rxBytes += v }
                    case "tx_bytes":
                        if let v = UInt64(parts[1].trimmingCharacters(in: .whitespaces)) { txBytes += v }
                    case "last_handshake_time_sec":
                        if let v = Int64(parts[1].trimmingCharacters(in: .whitespaces)) {
                            lastHandshakeMs = max(lastHandshakeMs, v * 1000)
                        }
                    default:
                        continue
                    }
                }
            }

            let payload: [String: Any] = [
                "rxBytes": rxBytes,
                "txBytes": txBytes,
                "lastHandshake": lastHandshakeMs
            ]
            let encoded = try? JSONSerialization.data(withJSONObject: payload, options: [])
            completionHandler?(encoded)
        }
    }

    override func sleep(completionHandler: @escaping () -> Void) {
        completionHandler()
    }

    override func wake() {}

    enum TunnelProviderError: LocalizedError {
        case missingConfiguration
        case adapter(String)

        var errorDescription: String? {
            switch self {
            case .missingConfiguration:
                return "WireGuard configuration មិនមានក្នុងប្រព័ន្ធ។"
            case .adapter(let message):
                return message
            }
        }
    }
}
