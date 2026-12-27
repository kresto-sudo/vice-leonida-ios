import Foundation
import SceneKit
import SwiftUI

// MARK: - Graphics & Time Presets

enum GraphicsQuality: String, CaseIterable, Identifiable {
    case ultra = "Ultra"
    case high = "High"
    case performance = "Fast"
    var id: String { rawValue }
}

enum TimeOfDay: Int, CaseIterable {
    case sunset = 0
    case noon = 1
    case midnight = 2

    var label: String {
        switch self {
        case .sunset: return "Sunset"
        case .noon: return "Noon"
        case .midnight: return "Midnight"
        }
    }

    var sunEuler: SCNVector3 {
        switch self {
        case .sunset: return SCNVector3(-0.28, 0.92, 0)
        case .noon: return SCNVector3(-1.12, 0.55, 0)
        case .midnight: return SCNVector3(-0.62, -0.78, 0)
        }
    }

    var sunColor: UIColor {
        switch self {
        case .sunset: return UIColor(red: 1.0, green: 0.62, blue: 0.36, alpha: 1)
        case .noon: return UIColor(red: 1.0, green: 0.97, blue: 0.90, alpha: 1)
        case .midnight: return UIColor(red: 0.36, green: 0.48, blue: 0.85, alpha: 1)
        }
    }

    var sunIntensity: CGFloat {
        switch self {
        case .sunset: return 1450
        case .noon: return 1650
        case .midnight: return 320
        }
    }

    var ambientColor: UIColor {
        switch self {
        case .sunset: return UIColor(red: 0.42, green: 0.25, blue: 0.36, alpha: 1)
        case .noon: return UIColor(red: 0.45, green: 0.56, blue: 0.68, alpha: 1)
        case .midnight: return UIColor(red: 0.09, green: 0.11, blue: 0.22, alpha: 1)
        }
    }

    var fogColor: UIColor {
        switch self {
        case .sunset: return UIColor(red: 0.92, green: 0.52, blue: 0.42, alpha: 1)
        case .noon: return UIColor(red: 0.66, green: 0.84, blue: 0.96, alpha: 1)
        case .midnight: return UIColor(red: 0.05, green: 0.06, blue: 0.14, alpha: 1)
        }
    }

    var nightFactor: Float {
        switch self {
        case .sunset: return 0.48
        case .noon: return 0.0
        case .midnight: return 1.0
        }
    }
}

enum CameraMode: Int, CaseIterable {
    case chase = 0
    case cinematic = 1
    case hood = 2

    var label: String {
        switch self {
        case .chase: return "Chase Cam"
        case .cinematic: return "Cinematic Cam"
        case .hood: return "Hood Cam"
        }
    }
}

// MARK: - Weapons & Vehicles

struct WeaponSpec {
    let name: String
    let damage: Float
    let fireInterval: TimeInterval
    let range: Float
    let isAutomatic: Bool
    let isMelee: Bool
}

let kWeapons: [WeaponSpec] = [
    WeaponSpec(name: "FISTS", damage: 24, fireInterval: 0.42, range: 3.6, isAutomatic: false, isMelee: true),
    WeaponSpec(name: "VICE 9MM", damage: 34, fireInterval: 0.24, range: 95, isAutomatic: false, isMelee: false),
    WeaponSpec(name: "NEON SMG", damage: 19, fireInterval: 0.09, range: 82, isAutomatic: true, isMelee: false)
]

enum VehicleArchetype: String, CaseIterable {
    case supercar
    case muscle
    case convertible
    case police
    case suv
    case van

    var displayName: String {
        switch self {
        case .supercar: return "CHEETAH GT"
        case .muscle: return "STALLION V8"
        case .convertible: return "SOLSTICE SPIDER"
        case .police: return "LCPD ENFORCER"
        case .suv: return "BISON 4X4"
        case .van: return "MULE VAN"
        }
    }

    var maxSpeed: Float {
        switch self {
        case .supercar: return 64
        case .muscle: return 54
        case .convertible: return 56
        case .police: return 58
        case .suv: return 46
        case .van: return 40
        }
    }

    var accel: Float {
        switch self {
        case .supercar: return 36
        case .muscle: return 31
        case .convertible: return 32
        case .police: return 34
        case .suv: return 25
        case .van: return 20
        }
    }

    var brake: Float {
        switch self {
        case .supercar: return 48
        case .muscle: return 42
        case .convertible: return 44
        case .police: return 46
        case .suv: return 38
        case .van: return 34
        }
    }

    var turnRate: Float {
        switch self {
        case .supercar: return 2.35
        case .muscle: return 2.25
        case .convertible: return 2.45
        case .police: return 2.35
        case .suv: return 2.0
        case .van: return 1.85
        }
    }

    var grip: Float {
        switch self {
        case .supercar: return 6.4
        case .muscle: return 5.2
        case .convertible: return 6.0
        case .police: return 6.2
        case .suv: return 5.5
        case .van: return 5.0
        }
    }

    var driftGrip: Float {
        switch self {
        case .supercar: return 1.9
        case .muscle: return 1.5
        case .convertible: return 1.8
        case .police: return 2.0
        case .suv: return 2.2
        case .van: return 2.4
        }
    }

    var maxHP: Float {
        switch self {
        case .supercar: return 130
        case .muscle: return 150
        case .convertible: return 120
        case .police: return 180
        case .suv: return 230
        case .van: return 220
        }
    }

    var width: Float {
        switch self {
        case .supercar: return 2.15
        case .muscle: return 2.08
        case .convertible: return 2.04
        case .police: return 2.08
        case .suv: return 2.22
        case .van: return 2.18
        }
    }

    var length: Float {
        switch self {
        case .supercar: return 4.55
        case .muscle: return 4.65
        case .convertible: return 4.40
        case .police: return 4.75
        case .suv: return 4.85
        case .van: return 5.10
        }
    }

    var wheelX: Float { width * 0.45 }
    var wheelZ: Float { length * 0.31 }
    var wheelR: Float {
        switch self {
        case .suv, .van: return 0.44
        default: return 0.38
        }
    }
}

enum VehicleRole {
    case parked
    case traffic
    case police
    case target
}

// MARK: - World Geometry & Collision Records

struct BuildingCollider {
    let minX: Float
    let maxX: Float
    let minZ: Float
    let maxZ: Float
    let height: Float
    let isGarage: Bool
}

struct StuntRamp {
    let x: Float
    let z: Float
    let width: Float
    let height: Float
    let length: Float
    let yaw: Float
    let name: String
}

final class DestructibleProp {
    let node: SCNNode
    let type: String
    var x: Float
    var y: Float
    var z: Float
    var vx: Float = 0
    var vy: Float = 0
    var vz: Float = 0
    var rx: Float = 0
    var ry: Float = 0
    var vrx: Float = 0
    var vry: Float = 0
    var isHit: Bool = false

    init(node: SCNNode, type: String, x: Float, y: Float, z: Float) {
        self.node = node
        self.type = type
        self.x = x
        self.y = y
        self.z = z
    }
}

final class CashStash {
    let node: SCNNode
    let x: Float
    let z: Float
    let value: Int
    var collected: Bool = false

    init(node: SCNNode, x: Float, z: Float, value: Int = 1000) {
        self.node = node
        self.x = x
        self.z = z
        self.value = value
    }
}

// MARK: - Live Multi-Touch Input Bridge

final class TouchInputState {
    var joyX: Float = 0       // -1 (left) .. +1 (right)
    var joyY: Float = 0       // -1 (up) .. +1 (down)
    var gas: Bool = false
    var brake: Bool = false
    var drift: Bool = false
    var nitro: Bool = false
    var fire: Bool = false
    var justFired: Bool = false
    var jump: Bool = false
    var cameraDeltaX: Float = 0
    var cameraDeltaY: Float = 0
    var isDraggingCamera: Bool = false
}

// MARK: - Minimap & SwiftUI HUD State

struct MinimapBlip: Identifiable {
    let id: Int
    let x: Float
    let z: Float
    let kind: BlipKind

    enum BlipKind {
        case policeRed, policeBlue, target, parked, stash
    }
}

struct BannerState: Equatable {
    let title: String
    let subtitle: String
    let accentHex: UInt
}

final class GameHUDModel: ObservableObject {
    @Published var isStarted: Bool = false
    @Published var isPaused: Bool = false
    @Published var showHelp: Bool = false
    @Published var quality: GraphicsQuality = .high
    @Published var timeOfDay: TimeOfDay = .sunset
    @Published var cameraMode: CameraMode = .chase
    @Published var radioLabel: String = "WAVE 103"

    @Published var cash: Int = 500
    @Published var wantedStars: Int = 0
    @Published var isEvadingPolice: Bool = false
    @Published var playerHP: Float = 100
    @Published var playerArmor: Float = 100
    @Published var district: String = "OCEAN DRIVE"

    @Published var inVehicle: Bool = true
    @Published var speedMPH: Int = 0
    @Published var gearText: String = "N"
    @Published var vehicleName: String = "CHEETAH GT"
    @Published var nitroFraction: Float = 1.0
    @Published var vehicleHPFraction: Float = 1.0
    @Published var nearVehiclePrompt: String? = nil
    @Published var nearVehicleHighlight: Bool = false

    @Published var weaponName: String = "VICE 9MM"
    @Published var weaponAmmoText: String = "96"

    @Published var activeMissionTitle: String? = nil
    @Published var activeMissionObjective: String = ""
    @Published var activeMissionTimeText: String = ""

    @Published var toastText: String? = nil
    @Published var banner: BannerState? = nil

    // Radar snapshot updated ~20Hz
    @Published var playerX: Float = 94
    @Published var playerZ: Float = -32
    @Published var cameraYaw: Float = .pi
    @Published var waypoint: (x: Float, z: Float, isMission: Bool)? = (90, -85, false)
    @Published var blips: [MinimapBlip] = []
    var buildings2D: [BuildingCollider] = []
    var ramps2D: [StuntRamp] = []
}

// MARK: - World Constants

enum WorldConfig {
    static let roadX: [Float] = [-210, -110, -10, 90]
    static let roadZ: [Float] = [-210, -110, -10, 90, 190]
    static let roadWidth: Float = 18
    static let minX: Float = -265
    static let maxX: Float = 160
    static let minZ: Float = -265
    static let maxZ: Float = 255
    static let payNSprayX: Float = -160
    static let payNSprayZ: Float = 40

    static let carPalette: [UIColor] = [
        UIColor(red: 0.98, green: 0.34, blue: 0.44, alpha: 1), // Vice Sunset Coral
        UIColor(red: 0.10, green: 0.84, blue: 0.92, alpha: 1), // Electric Aqua
        UIColor(red: 1.00, green: 0.72, blue: 0.16, alpha: 1), // Leonida Gold
        UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1), // Pearl White
        UIColor(red: 0.18, green: 0.50, blue: 0.96, alpha: 1), // Miami Sapphire
        UIColor(red: 0.96, green: 0.44, blue: 0.14, alpha: 1), // Sunset Tangerine
        UIColor(red: 0.20, green: 0.82, blue: 0.48, alpha: 1), // Emerald Mint
        UIColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1)  // Midnight Obsidian
    ]

    static func district(x: Float, z: Float) -> String {
        if x > 110 { return "VICE BEACH" }
        if x > 60 { return "OCEAN DRIVE" }
        if z > 125 { return "VICE MARINA & DOCKS" }
        if z < -125 { return "PALM HEIGHTS" }
        if x < -120 { return "SUNSET STRIP" }
        return "DOWNTOWN VICE"
    }
}

// MARK: - Seeded Deterministic PRNG

struct SeededRNG {
    private var state: UInt32 = 133742

    mutating func nextFloat() -> Float {
        state = state &* 1664525 &+ 1013904223
        return Float(state) / Float(UInt32.max)
    }

    mutating func range(_ a: Float, _ b: Float) -> Float {
        a + nextFloat() * (b - a)
    }

    mutating func pick<T>(_ array: [T]) -> T {
        let idx = Int(nextFloat() * Float(array.count)) % array.count
        return array[idx]
    }
}
