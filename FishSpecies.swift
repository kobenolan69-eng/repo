import Foundation
import CoreGraphics

enum RarityTier: String, CaseIterable, Codable {
    case common = "Common"
    case uncommon = "Uncommon"
    case rare = "Rare"
    case epic = "Abyssal"
    case mythic = "Hadal Myth"

    var baseColor: (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .common: return (0.35, 0.78, 0.92)
        case .uncommon: return (0.95, 0.72, 0.25)
        case .rare: return (0.92, 0.36, 0.58)
        case .epic: return (0.32, 0.95, 0.78)
        case .mythic: return (0.78, 0.45, 1.00)
        }
    }

    var badgeHex: UInt32 {
        switch self {
        case .common: return 0x59C7EB
        case .uncommon: return 0xF2B840
        case .rare: return 0xEB5C94
        case .epic: return 0x52F2C7
        case .mythic: return 0xC773FF
        }
    }
}

enum FishSilhouette: String, Codable {
    case dartFish
    case reefBream
    case lanternAngler
    case glassRibbon
    case trenchLeviathan
}

struct FishSpecies: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let scientificName: String
    let rarity: RarityTier
    let minDepth: Int
    let maxDepth: Int
    let photoPayout: Int
    let speed: CGFloat
    let silhouette: FishSilhouette
    let bioluminescent: Bool
    let fieldNotes: String

    static let catalog: [FishSpecies] = [
        FishSpecies(
            id: "sunlit_chromis",
            name: "Sunlit Chromis",
            scientificName: "Chromis helios",
            rarity: .common,
            minDepth: 5,
            maxDepth: 120,
            photoPayout: 25,
            speed: 58,
            silhouette: .dartFish,
            bioluminescent: false,
            fieldNotes: "Schools near upper thermoclines; easy to frame in clear daylight."
        ),
        FishSpecies(
            id: "amber_snapper",
            name: "Amber Reef Snapper",
            scientificName: "Lutjanus fulvus",
            rarity: .common,
            minDepth: 15,
            maxDepth: 180,
            photoPayout: 40,
            speed: 66,
            silhouette: .reefBream,
            bioluminescent: false,
            fieldNotes: "Curious mid-water swimmer that angles toward gentle bathysphere lights."
        ),
        FishSpecies(
            id: "cobalt_mackerel",
            name: "Cobalt Drift Mackerel",
            scientificName: "Scomber cyaneus",
            rarity: .uncommon,
            minDepth: 90,
            maxDepth: 340,
            photoPayout: 85,
            speed: 96,
            silhouette: .dartFish,
            bioluminescent: false,
            fieldNotes: "Swift twilight cruiser requiring steady camera alignment before snapping."
        ),
        FishSpecies(
            id: "goldfin_trigger",
            name: "Goldfin Pelagic Trigger",
            scientificName: "Balistes auripinna",
            rarity: .uncommon,
            minDepth: 140,
            maxDepth: 420,
            photoPayout: 120,
            speed: 78,
            silhouette: .reefBream,
            bioluminescent: true,
            fieldNotes: "Dorsal spines shimmer faintly as ambient sunlight fades below 150m."
        ),
        FishSpecies(
            id: "rose_lanternfish",
            name: "Rose-Spined Lanternfish",
            scientificName: "Myctophum roseum",
            rarity: .rare,
            minDepth: 280,
            maxDepth: 680,
            photoPayout: 240,
            speed: 88,
            silhouette: .lanternAngler,
            bioluminescent: true,
            fieldNotes: "Photophores pulse in rhythmic bursts; high value for bathysphere archives."
        ),
        FishSpecies(
            id: "prism_oarfish",
            name: "Prismatic Ribbonfish",
            scientificName: "Regalecus prismatica",
            rarity: .rare,
            minDepth: 360,
            maxDepth: 780,
            photoPayout: 320,
            speed: 72,
            silhouette: .glassRibbon,
            bioluminescent: true,
            fieldNotes: "Undulates vertically through midnight water; rare sight in the bathypelagic."
        ),
        FishSpecies(
            id: "emerald_angler",
            name: "Emerald Lure Angler",
            scientificName: "Melanocetus viridis",
            rarity: .epic,
            minDepth: 620,
            maxDepth: 1150,
            photoPayout: 580,
            speed: 62,
            silhouette: .lanternAngler,
            bioluminescent: true,
            fieldNotes: "Dangles an emerald esca in near-total darkness; high pressure demands hull care."
        ),
        FishSpecies(
            id: "abyssal_gulper",
            name: "Abyssal Phantom Eel",
            scientificName: "Eurypharynx umbra",
            rarity: .epic,
            minDepth: 750,
            maxDepth: 1300,
            photoPayout: 750,
            speed: 82,
            silhouette: .glassRibbon,
            bioluminescent: true,
            fieldNotes: "Elongated silhouette emerges abruptly in the bathysphere searchlight beam."
        ),
        FishSpecies(
            id: "hadal_leviathan",
            name: "Hadal Crown Leviathan",
            scientificName: "Bathytitan regalis",
            rarity: .mythic,
            minDepth: 1100,
            maxDepth: 1800,
            photoPayout: 1500,
            speed: 92,
            silhouette: .trenchLeviathan,
            bioluminescent: true,
            fieldNotes: "Legendary deep-trench resident. Capturing clear proof funds major upgrades."
        )
    ]

    static func eligibleSpecies(forDepth depth: Int) -> [FishSpecies] {
        let matches = catalog.filter { depth >= $0.minDepth && depth <= $0.maxDepth }
        if !matches.isEmpty { return matches }
        if depth < 5 { return [catalog[0]] }
        return [catalog.last!]
    }
}
