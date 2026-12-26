import Foundation
import MultipeerConnectivity
import UIKit

enum PeerRole {
    case host
    case remote
}

enum PeerState: Equatable {
    case idle
    case advertising
    case browsing
    case connecting
    case connected
    case failed(String)
}

struct DiscoveredPeer: Identifiable {
    let peer: MCPeerID

    var id: String { peer.displayName }
    var name: String { peer.displayName }
}

final class PeerSession: NSObject {
    static let serviceType = "dualscan"
    private static let discoveryRoleKey = "role"
    private static let discoveryRoleValue = "scan"

    let role: PeerRole

    private let localPeerID: MCPeerID
    private let session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var connectedPeerIDs: [MCPeerID] = []
    private var foundPeers: [DiscoveredPeer] = []
    private var isActive = false

    private(set) var state: PeerState = .idle

    var onStateChange: ((PeerState) -> Void)?
    var onPeerCountChange: ((Int) -> Void)?
    var onFoundPeersChange: (([DiscoveredPeer]) -> Void)?
    var onCommand: (([String: Any]) -> Void)?
    var onPreview: ((Data) -> Void)?
    var onError: ((String) -> Void)?

    init(role: PeerRole) {
        self.role = role
        let rawName = UIDevice.current.name.trimmingCharacters(in: .whitespacesAndNewlines)
        var trimmedName = ""
        for character in rawName {
            let candidate = trimmedName + String(character)
            if candidate.utf8.count > 60 { break }
            trimmedName = candidate
        }
        let peerName = trimmedName.isEmpty ? "iPhone" : trimmedName
        let peerID = MCPeerID(displayName: peerName)
        self.localPeerID = peerID
        self.session = MCSession(
            peer: peerID,
            securityIdentity: nil,
            encryptionPreference: .required
        )
        super.init()
        session.delegate = self
    }

    func start() {
        guard !isActive else { return }
        isActive = true
        foundPeers.removeAll()
        onFoundPeersChange?(foundPeers)

        switch role {
        case .host:
            let advertiser = MCNearbyServiceAdvertiser(
                peer: localPeerID,
                discoveryInfo: [Self.discoveryRoleKey: Self.discoveryRoleValue],
                serviceType: Self.serviceType
            )
            advertiser.delegate = self
            self.advertiser = advertiser
            advertiser.startAdvertisingPeer()
            setState(.advertising)

        case .remote:
            let browser = MCNearbyServiceBrowser(peer: localPeerID, serviceType: Self.serviceType)
            browser.delegate = self
            self.browser = browser
            browser.startBrowsingForPeers()
            setState(.browsing)
        }
    }

    func stop() {
        isActive = false
        advertiser?.stopAdvertisingPeer()
        advertiser?.delegate = nil
        advertiser = nil
        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        browser = nil
        session.disconnect()
        connectedPeerIDs.removeAll()
        foundPeers.removeAll()
        setState(.idle)
        onPeerCountChange?(0)
        onFoundPeersChange?([])
    }

    func restartDiscovery() {
        guard role == .remote, isActive, state != .connecting, state != .connected else { return }
        restartBrowsing()
    }

    func connect(to peer: MCPeerID) {
        guard role == .remote, isActive, state != .connecting, state != .connected else { return }
        setState(.connecting)
        browser?.invitePeer(peer, to: session, withContext: nil, timeout: 20)

        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
            guard let self = self, self.isActive, self.state == .connecting else { return }
            self.restartBrowsing()
        }
    }

    func sendCommand(_ command: [String: Any]) {
        let peers = session.connectedPeers
        guard !peers.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: command) else { return }
        try? session.send(data, toPeers: peers, with: .reliable)
    }

    func sendPreview(_ jpeg: Data) {
        let peers = session.connectedPeers
        guard !peers.isEmpty else { return }
        var packet = Data([0x01])
        packet.append(jpeg)
        try? session.send(packet, toPeers: peers, with: .unreliable)
    }

    private func restartBrowsing() {
        guard isActive, role == .remote, let browser = browser else { return }
        foundPeers.removeAll()
        onFoundPeersChange?(foundPeers)
        browser.stopBrowsingForPeers()
        browser.startBrowsingForPeers()
        setState(.browsing)
    }

    private func setState(_ newState: PeerState) {
        guard state != newState else { return }
        state = newState
        onStateChange?(newState)
    }

    private func handlePeerConnected(_ peerID: MCPeerID) {
        if !connectedPeerIDs.contains(where: { $0.displayName == peerID.displayName }) {
            connectedPeerIDs.append(peerID)
        }
        setState(.connected)
        onPeerCountChange?(connectedPeerIDs.count)
    }

    private func handlePeerDisconnected(_ peerID: MCPeerID) {
        connectedPeerIDs.removeAll { $0.displayName == peerID.displayName }
        let count = connectedPeerIDs.count
        onPeerCountChange?(count)

        guard count == 0 else { return }
        if role == .remote {
            restartBrowsing()
        } else {
            setState(.advertising)
        }
    }
}

// MARK: - MCSessionDelegate

extension PeerSession: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        DispatchQueue.main.async {
            guard self.isActive else { return }
            switch state {
            case .connected:
                self.handlePeerConnected(peerID)
            case .notConnected:
                self.handlePeerDisconnected(peerID)
            case .connecting:
                if self.role == .remote && self.connectedPeerIDs.isEmpty {
                    self.setState(.connecting)
                }
            @unknown default:
                break
            }
        }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        DispatchQueue.main.async {
            guard self.isActive else { return }
            if data.first == 0x01 {
                self.onPreview?(Data(data.dropFirst()))
            } else if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                self.onCommand?(object)
            }
        }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {
        // Not used.
    }

    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {
        // Not used.
    }

    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {
        // Not used.
    }
}

// MARK: - MCNearbyServiceAdvertiserDelegate

extension PeerSession: MCNearbyServiceAdvertiserDelegate {
    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        DispatchQueue.main.async {
            guard self.isActive else {
                invitationHandler(false, nil)
                return
            }
            invitationHandler(true, self.session)
        }
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        DispatchQueue.main.async {
            guard self.isActive else { return }
            let message = "无法开启附近连接：\(error.localizedDescription)"
            self.setState(.failed(message))
            self.onError?(message)
        }
    }
}

// MARK: - MCNearbyServiceBrowserDelegate

extension PeerSession: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        DispatchQueue.main.async {
            guard self.isActive, self.role == .remote else { return }
            if let info = info, info[Self.discoveryRoleKey] != Self.discoveryRoleValue {
                return
            }
            guard !self.foundPeers.contains(where: { $0.peer.displayName == peerID.displayName }) else { return }
            self.foundPeers.append(DiscoveredPeer(peer: peerID))
            self.onFoundPeersChange?(self.foundPeers)
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        DispatchQueue.main.async {
            guard self.isActive, self.role == .remote else { return }
            self.foundPeers.removeAll { $0.peer.displayName == peerID.displayName }
            self.onFoundPeersChange?(self.foundPeers)
        }
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        DispatchQueue.main.async {
            guard self.isActive else { return }
            let message = "无法搜索附近手机：\(error.localizedDescription)"
            self.setState(.failed(message))
            self.onError?(message)
        }
    }
}
