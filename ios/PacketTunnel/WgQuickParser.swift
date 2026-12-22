import Foundation

enum WgQuickParser {
    struct ParseError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func parse(_ text: String, name: String) throws -> TunnelConfiguration {
        var privateKey: PrivateKey?
        var addresses: [String] = []
        var dnsList: [String] = []
        var searchDomains: [String] = []
        var mtu: UInt16?

        var peers: [PeerConfiguration] = []
        var currentPeer: [String: String]?

        func flushPeer() throws {
            guard let dict = currentPeer else { return }
            currentPeer = nil
            guard let pubStr = dict["publickey"], let publicKey = PublicKey(base64Key: pubStr) else {
                throw ParseError(message: "[Peer] ខ្វះ PublicKey ឬ PublicKey មិនត្រឹមត្រូវ។")
            }
            var peer = PeerConfiguration(publicKey: publicKey)
            if let pskStr = dict["presharedkey"], !pskStr.isEmpty {
                guard let psk = PreSharedKey(base64Key: pskStr) else {
                    throw ParseError(message: "PresharedKey មិនត្រឹមត្រូវ។")
                }
                peer.preSharedKey = psk
            }
            if let allowed = dict["allowedips"] {
                let ranges = allowed.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }.compactMap { normalizeCIDR($0).flatMap { IPAddressRange(from: $0) } }
                guard !ranges.isEmpty else {
                    throw ParseError(message: "AllowedIPs មិនត្រឹមត្រូវ។")
                }
                peer.allowedIPs = ranges
            } else {
                peer.allowedIPs = [IPAddressRange(from: "0.0.0.0/0")!, IPAddressRange(from: "::/0")!]
            }
            if let ep = dict["endpoint"], !ep.isEmpty {
                guard let endpoint = Endpoint(from: ep) else {
                    throw ParseError(message: "Endpoint មិនត្រឹមត្រូវ: \(ep)")
                }
                peer.endpoint = endpoint
            }
            if let ka = dict["persistentkeepalive"], let seconds = UInt16(ka) {
                peer.persistentKeepAlive = seconds
            }
            peers.append(peer)
        }

        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false)
        for rawLine in lines {
            // Strip comments (# or ;), ignoring lines with only comments
            var line = rawLine
            if let hashRange = line.range(of: "#") {
                line = line[..<hashRange.lowerBound]
            }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                let section = String(trimmed.dropFirst().dropLast()).lowercased()
                if section == "peer" {
                    try flushPeer()
                    currentPeer = [:]
                } else if section == "interface" {
                    try flushPeer()
                }
                continue
            }

            guard let eqIndex = trimmed.firstIndex(of: "=") else { continue }
            let key = String(trimmed[..<eqIndex]).trimmingCharacters(in: .whitespaces).lowercased()
            let value = String(trimmed[trimmed.index(after: eqIndex)...]).trimmingCharacters(in: .whitespaces)

            if currentPeer != nil {
                currentPeer![key] = value
            } else {
                switch key {
                case "privatekey":
                    privateKey = PrivateKey(base64Key: value)
                case "address":
                    addresses += value.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }.compactMap { normalizeCIDR($0) }
                case "dns":
                    for item in value.split(separator: ",") {
                        let entry = String(item).trimmingCharacters(in: .whitespaces)
                        if entry.contains(":") || entry.first?.isNumber == true {
                            dnsList.append(entry)
                        } else if !entry.isEmpty {
                            searchDomains.append(entry)
                        }
                    }
                case "mtu":
                    mtu = UInt16(value)
                default:
                    break
                }
            }
        }
        try flushPeer()

        guard let pk = privateKey else {
            throw ParseError(message: "[Interface] ខ្វះ PrivateKey ឬ PrivateKey មិនត្រឹមត្រូវ។")
        }
        guard !addresses.isEmpty else {
            throw ParseError(message: "[Interface] ខ្វះ Address សម្រាប់ឧបករណ៍។")
        }
        let parsedAddresses = addresses.compactMap { IPAddressRange(from: $0) }
        guard !parsedAddresses.isEmpty else {
            throw ParseError(message: "Address មិនត្រឹមត្រូវ។")
        }
        guard !peers.isEmpty else {
            throw ParseError(message: "ខ្វះ [Peer] នៅក្នុង config។")
        }

        var interface = InterfaceConfiguration(privateKey: pk)
        interface.addresses = parsedAddresses
        interface.dns = dnsList.compactMap { DNSServer(from: $0) }
        interface.dnsSearch = searchDomains
        interface.mtu = mtu

        return TunnelConfiguration(name: name, interface: interface, peers: peers)
    }

    private static func normalizeCIDR(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains("/") { return trimmed }
        return trimmed.contains(":") ? "\(trimmed)/128" : "\(trimmed)/32"
    }
}
