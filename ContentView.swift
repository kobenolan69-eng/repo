import SwiftUI
import SpriteKit

struct ContentView: View {
    @StateObject private var gameState = GameState()
    @State private var scene: OceanScene?
    @State private var showLogSheet = false
    @State private var showUpgradeSheet = false
    @State private var lastPhoto: PhotoRecord?

    var body: some View {
        ZStack {
            if let activeScene = scene {
                SpriteView(scene: activeScene)
                    .ignoresSafeArea()
            } else {
                Color(red: 0.04, green: 0.16, blue: 0.28)
                    .ignoresSafeArea()
            }

            VStack(spacing: 10) {
                topTelemetryBar
                if let banner = gameState.statusBanner {
                    Text(banner)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.62))
                        .clipShape(Capsule())
                }
                Spacer()
                bottomControlsBar
            }
            .padding()
        }
        .onAppear {
            if scene == nil {
                let newScene = OceanScene(size: UIScreen.main.bounds.size)
                newScene.scaleMode = .resizeFill
                newScene.gameState = gameState
                newScene.onPhotoCaptured = { record in
                    lastPhoto = record
                }
                newScene.onOutOfOxygen = {
                    showUpgradeSheet = true
                }
                scene = newScene
            }
        }
        .sheet(isPresented: $showLogSheet) {
            SpecimenLogView(gameState: gameState)
        }
        .sheet(isPresented: $showUpgradeSheet) {
            BathysphereDockView(gameState: gameState, scene: scene)
        }
    }

    private var topTelemetryBar: some View {
        HStack(spacing: 12) {
            // Credits badge
            Label("\(gameState.credits) cr", systemImage: "dollarsign.circle.fill")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundColor(.yellow)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.62))
                .clipShape(Capsule())

            // Depth readout
            Label("\(gameState.currentDepthMeters)m", systemImage: "arrow.down.to.line")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundColor(.cyan)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.black.opacity(0.62))
                .clipShape(Capsule())

            // Oxygen bar
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Image(systemName: "lungs.fill")
                        .foregroundColor(oxygenColor)
                    Text("O2 \(Int(gameState.currentOxygen))/\(Int(gameState.maxOxygen))")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundColor(.white)
                }
                ProgressView(value: gameState.currentOxygen, total: max(1, gameState.maxOxygen))
                    .tint(oxygenColor)
                    .frame(width: 110)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.62))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Spacer()

            Button {
                showLogSheet = true
            } label: {
                Label("Log (\(gameState.photoLog.count))", systemImage: "camera.metering.spot")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.75))
                    .clipShape(Capsule())
            }

            Button {
                showUpgradeSheet = true
            } label: {
                Label("Dock", systemImage: "wrench.and.screwdriver.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.yellow)
                    .clipShape(Capsule())
            }
        }
    }

    private var oxygenColor: Color {
        let ratio = gameState.currentOxygen / max(1, gameState.maxOxygen)
        if ratio > 0.45 { return .mint }
        if ratio > 0.20 { return .orange }
        return .red
    }

    private var bottomControlsBar: some View {
        HStack {
            if !gameState.isDiving {
                Button {
                    gameState.startDive()
                } label: {
                    Label("Begin Dive", systemImage: "arrow.down.circle.fill")
                        .font(.headline)
                        .foregroundColor(.black)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.cyan)
                        .clipShape(Capsule())
                }
            } else {
                Button {
                    gameState.endDive(reason: "Surfaced safely. Visit Dock to upgrade or dive again.")
                } label: {
                    Label("Surface", systemImage: "arrow.up.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.65))
                        .clipShape(Capsule())
                }
            }

            Spacer()

            // Camera Shutter Button
            Button {
                if !gameState.isDiving {
                    gameState.startDive()
                }
                scene?.triggerCameraShutter()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.28))
                        .frame(width: 78, height: 78)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 62, height: 62)
                    Image(systemName: "camera.fill")
                        .font(.title2)
                        .foregroundColor(.black)
                }
            }
        }
    }
}

struct BathysphereDockView: View {
    @ObservedObject var gameState: GameState
    var scene: OceanScene?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("Bathysphere Status") {
                    HStack {
                        Text("Credits Available")
                        Spacer()
                        Text("\(gameState.credits) cr").bold().foregroundColor(.orange)
                    }
                    HStack {
                        Text("Deepest Dive")
                        Spacer()
                        Text("\(gameState.deepestReachMeters)m").monospacedDigit()
                    }
                    HStack {
                        Text("Photographs Recorded")
                        Spacer()
                        Text("\(gameState.photoLog.count)").monospacedDigit()
                    }
                }

                Section("Upgrades") {
                    upgradeRow(
                        title: "Oxygen Tank (Lv.\(gameState.oxygenTankLevel))",
                        subtitle: "Max O2: \(Int(gameState.computedMaxOxygen))",
                        cost: gameState.oxygenUpgradeCost,
                        action: gameState.buyOxygenUpgrade
                    )
                    upgradeRow(
                        title: "Searchlight Beam (Lv.\(gameState.spotlightLevel))",
                        subtitle: "Illuminates darker depths",
                        cost: gameState.spotlightUpgradeCost,
                        action: gameState.buySpotlightUpgrade
                    )
                    upgradeRow(
                        title: "Hydro-Thrusters (Lv.\(gameState.thrusterLevel))",
                        subtitle: "Speed x\(String(format: "%.2f", gameState.thrusterSpeedMultiplier))",
                        cost: gameState.thrusterUpgradeCost,
                        action: gameState.buyThrusterUpgrade
                    )
                    upgradeRow(
                        title: "Camera Optics (Lv.\(gameState.cameraLensLevel))",
                        subtitle: "Photo value x\(String(format: "%.2f", gameState.lensBonusMultiplier))",
                        cost: gameState.cameraUpgradeCost,
                        action: gameState.buyCameraUpgrade
                    )
                }
            }
            .navigationTitle("Bathysphere Dock")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Dive") {
                        dismiss()
                        gameState.startDive()
                    }
                }
            }
        }
    }

    private func upgradeRow(title: String, subtitle: String, cost: Int, action: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Button("Upgrade (\(cost) cr)", action: action)
                .buttonStyle(.borderedProminent)
                .disabled(gameState.credits < cost)
        }
    }
}

struct SpecimenLogView: View {
    @ObservedObject var gameState: GameState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("Species Field Guide (\(gameState.photographedSpeciesCounts.count)/\(FishSpecies.catalog.count) Discovered)") {
                    ForEach(FishSpecies.catalog) { fish in
                        let count = gameState.photographedSpeciesCounts[fish.id] ?? 0
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(count > 0 ? fish.name : "??? (\(fish.rarity.rawValue))")
                                    .font(.headline)
                                Spacer()
                                Text("Base \(fish.photoPayout) cr")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundColor(.green)
                            }
                            Text("Depth: \(fish.minDepth)m–\(fish.maxDepth)m • \(fish.rarity.rawValue) • Photos: \(count)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if count > 0 {
                                Text(fish.fieldNotes)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                if !gameState.photoLog.isEmpty {
                    Section("Recent Evidence Log") {
                        ForEach(gameState.photoLog) { item in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.speciesName).font(.subheadline.weight(.medium))
                                    Text("\(item.depthMeters)m • \(item.rarity.rawValue)")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("+\(item.payout) cr")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Evidence & Species")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
