import Foundation
import SwiftUI

struct PhotoRecord: Identifiable, Codable {
    let id: UUID
    let speciesId: String
    let speciesName: String
    let rarity: RarityTier
    let depthMeters: Int
    let payout: Int
    let timestamp: Date
}

final class GameState: ObservableObject {
    @Published var credits: Int {
        didSet { save() }
    }
    @Published var oxygenTankLevel: Int {
        didSet { save() }
    }
    @Published var spotlightLevel: Int {
        didSet { save() }
    }
    @Published var thrusterLevel: Int {
        didSet { save() }
    }
    @Published var cameraLensLevel: Int {
        didSet { save() }
    }

    // Live dive telemetry
    @Published var currentOxygen: Double = 100.0
    @Published var maxOxygen: Double = 100.0
    @Published var currentDepthMeters: Int = 0
    @Published var deepestReachMeters: Int = 0
    @Published var isDiving: Bool = false
    @Published var statusBanner: String? = nil

    // Recorded photographic evidence
    @Published var photoLog: [PhotoRecord] {
        didSet { save() }
    }
    @Published var photographedSpeciesCounts: [String: Int] {
        didSet { save() }
    }

    private let storageKey = "AbyssalLens.SaveData.v1"

    private struct SavePayload: Codable {
        var credits: Int
        var oxygenTankLevel: Int
        var spotlightLevel: Int
        var thrusterLevel: Int
        var cameraLensLevel: Int
        var deepestReachMeters: Int
        var photoLog: [PhotoRecord]
        var photographedSpeciesCounts: [String: Int]
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(SavePayload.self, from: data) {
            self.credits = decoded.credits
            self.oxygenTankLevel = max(1, decoded.oxygenTankLevel)
            self.spotlightLevel = max(1, decoded.spotlightLevel)
            self.thrusterLevel = max(1, decoded.thrusterLevel)
            self.cameraLensLevel = max(1, decoded.cameraLensLevel)
            self.deepestReachMeters = decoded.deepestReachMeters
            self.photoLog = decoded.photoLog
            self.photographedSpeciesCounts = decoded.photographedSpeciesCounts
        } else {
            self.credits = 60
            self.oxygenTankLevel = 1
            self.spotlightLevel = 1
            self.thrusterLevel = 1
            self.cameraLensLevel = 1
            self.deepestReachMeters = 0
            self.photoLog = []
            self.photographedSpeciesCounts = [:]
        }
        resetDiveTelemetry()
    }

    var computedMaxOxygen: Double {
        100.0 + Double(oxygenTankLevel - 1) * 35.0
    }

    var spotlightRadius: CGFloat {
        135.0 + CGFloat(spotlightLevel - 1) * 42.0
    }

    var thrusterSpeedMultiplier: CGFloat {
        1.0 + CGFloat(thrusterLevel - 1) * 0.18
    }

    var lensBonusMultiplier: Double {
        1.0 + Double(cameraLensLevel - 1) * 0.25
    }

    func upgradeCost(forCurrentLevel level: Int, baseCost: Int) -> Int {
        Int(Double(baseCost) * pow(1.65, Double(level - 1)))
    }

    var oxygenUpgradeCost: Int { upgradeCost(forCurrentLevel: oxygenTankLevel, baseCost: 75) }
    var spotlightUpgradeCost: Int { upgradeCost(forCurrentLevel: spotlightLevel, baseCost: 80) }
    var thrusterUpgradeCost: Int { upgradeCost(forCurrentLevel: thrusterLevel, baseCost: 70) }
    var cameraUpgradeCost: Int { upgradeCost(forCurrentLevel: cameraLensLevel, baseCost: 90) }

    func buyOxygenUpgrade() {
        let cost = oxygenUpgradeCost
        guard credits >= cost else { return }
        credits -= cost
        oxygenTankLevel += 1
        maxOxygen = computedMaxOxygen
        currentOxygen = maxOxygen
        showBanner("Oxygen Tank upgraded to Lv.\(oxygenTankLevel)")
    }

    func buySpotlightUpgrade() {
        let cost = spotlightUpgradeCost
        guard credits >= cost else { return }
        credits -= cost
        spotlightLevel += 1
        showBanner("Searchlight upgraded to Lv.\(spotlightLevel)")
    }

    func buyThrusterUpgrade() {
        let cost = thrusterUpgradeCost
        guard credits >= cost else { return }
        credits -= cost
        thrusterLevel += 1
        showBanner("Hydro-Thrusters upgraded to Lv.\(thrusterLevel)")
    }

    func buyCameraUpgrade() {
        let cost = cameraUpgradeCost
        guard credits >= cost else { return }
        credits -= cost
        cameraLensLevel += 1
        showBanner("Camera Optics upgraded to Lv.\(cameraLensLevel)")
    }

    func resetDiveTelemetry() {
        maxOxygen = computedMaxOxygen
        currentOxygen = maxOxygen
        currentDepthMeters = 0
    }

    func startDive() {
        resetDiveTelemetry()
        isDiving = true
        showBanner("Hatch sealed. Descend to photograph marine life!")
    }

    func endDive(reason: String) {
        isDiving = false
        showBanner(reason)
    }

    func recordPhoto(species: FishSpecies, depthMeters: Int, directHit: Bool) -> PhotoRecord {
        let isFirstDiscovery = (photographedSpeciesCounts[species.id] ?? 0) == 0
        let accuracyMult: Double = directHit ? 1.25 : 0.85
        let discoveryMult: Double = isFirstDiscovery ? 1.50 : 1.00
        let rawPayout = Double(species.photoPayout) * lensBonusMultiplier * accuracyMult * discoveryMult
        let finalPayout = max(10, Int(rawPayout.rounded()))

        credits += finalPayout
        photographedSpeciesCounts[species.id, default: 0] += 1

        let record = PhotoRecord(
            id: UUID(),
            speciesId: species.id,
            speciesName: species.name,
            rarity: species.rarity,
            depthMeters: depthMeters,
            payout: finalPayout,
            timestamp: Date()
        )
        photoLog.insert(record, at: 0)
        if photoLog.count > 60 {
            photoLog.removeLast()
        }

        let tag = isFirstDiscovery ? "NEW SPECIES! " : (directHit ? "SHARP SHOT! " : "")
        showBanner("\(tag)\(species.name) +\(finalPayout) cr")
        return record
    }

    func showBanner(_ message: String) {
        DispatchQueue.main.async {
            self.statusBanner = message
        }
    }

    private func save() {
        let payload = SavePayload(
            credits: credits,
            oxygenTankLevel: oxygenTankLevel,
            spotlightLevel: spotlightLevel,
            thrusterLevel: thrusterLevel,
            cameraLensLevel: cameraLensLevel,
            deepestReachMeters: deepestReachMeters,
            photoLog: photoLog,
            photographedSpeciesCounts: photographedSpeciesCounts
        )
        if let encoded = try? JSONEncoder().encode(payload) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }
}
