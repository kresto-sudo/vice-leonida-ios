import UIKit
import SceneKit

/// Generates crisp procedural PBR texture maps (Diffuse, Roughness, Emission, Skybox)
/// using UIKit CoreGraphics so the app ships with zero external image dependencies.
final class ProceduralTextures {
    static let shared = ProceduralTextures()

    let roadDiffuse: UIImage
    let roadRoughness: UIImage
    let facadeDiffuse: UIImage
    let facadeEmission: UIImage
    let sidewalkDiffuse: UIImage
    let sandDiffuse: UIImage

    private init() {
        (roadDiffuse, roadRoughness) = Self.makeRoadMaps()
        (facadeDiffuse, facadeEmission) = Self.makeFacadeMaps()
        sidewalkDiffuse = Self.makeSidewalkMap()
        sandDiffuse = Self.makeSandMap()
    }

    private static func makeRoadMaps() -> (UIImage, UIImage) {
        let size = CGSize(width: 512, height: 512)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1

        let diffuse = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.16, green: 0.17, blue: 0.21, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))

            // Subtle asphalt aggregate noise
            var rng = SeededRNG()
            for _ in 0..<2400 {
                let x = CGFloat(rng.nextFloat() * 512)
                let y = CGFloat(rng.nextFloat() * 512)
                let v = CGFloat(0.11 + rng.nextFloat() * 0.12)
                cg.setFillColor(UIColor(white: v, alpha: 0.65).cgColor)
                cg.fill(CGRect(x: x, y: y, width: 2, height: 2))
            }

            // Double amber center line
            cg.setFillColor(UIColor(red: 1.0, green: 0.78, blue: 0.28, alpha: 0.94).cgColor)
            cg.fill(CGRect(x: 248, y: 0, width: 5, height: 512))
            cg.fill(CGRect(x: 259, y: 0, width: 5, height: 512))

            // Crisp white shoulders
            cg.setFillColor(UIColor(white: 0.94, alpha: 0.85).cgColor)
            cg.fill(CGRect(x: 24, y: 0, width: 6, height: 512))
            cg.fill(CGRect(x: 482, y: 0, width: 6, height: 512))

            // Dashed lane dividers
            cg.setFillColor(UIColor(white: 0.92, alpha: 0.62).cgColor)
            for y in stride(from: 16, to: 512, by: 64) {
                cg.fill(CGRect(x: 136, y: y, width: 5, height: 32))
                cg.fill(CGRect(x: 371, y: y, width: 5, height: 32))
            }
        }

        // Roughness map: darker patches = glossy wet sunset puddles
        let roughness = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(white: 0.78, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            cg.setFillColor(UIColor(white: 0.28, alpha: 0.55).cgColor)
            cg.fillEllipse(in: CGRect(x: 50, y: 60, width: 170, height: 140))
            cg.fillEllipse(in: CGRect(x: 290, y: 260, width: 185, height: 155))
            cg.fillEllipse(in: CGRect(x: 120, y: 340, width: 140, height: 110))
        }
        return (diffuse, roughness)
    }

    private static func makeFacadeMaps() -> (UIImage, UIImage) {
        let size = CGSize(width: 512, height: 512)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        var rng = SeededRNG()

        var litGrid: [[Bool]] = Array(repeating: Array(repeating: false, count: 8), count: 8)
        for r in 0..<8 {
            for c in 0..<8 {
                litGrid[r][c] = rng.nextFloat() < 0.58
            }
        }

        let diffuse = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(white: 0.90, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))

            let cw: CGFloat = 64, ch: CGFloat = 64
            for r in 0..<8 {
                for c in 0..<8 {
                    let rect = CGRect(x: CGFloat(c) * cw + 9, y: CGFloat(r) * ch + 11, width: cw - 18, height: ch - 22)
                    if litGrid[r][c] {
                        cg.setFillColor(UIColor(red: 0.88, green: 0.84, blue: 0.78, alpha: 1).cgColor)
                    } else {
                        cg.setFillColor(UIColor(red: 0.24, green: 0.30, blue: 0.38, alpha: 1).cgColor)
                    }
                    cg.fill(rect)
                }
                // Art Deco floor cornice line
                cg.setFillColor(UIColor(white: 0.76, alpha: 1).cgColor)
                cg.fill(CGRect(x: 0, y: CGFloat(r + 1) * ch - 4, width: 512, height: 4))
            }
        }

        let emission = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor.black.cgColor)
            cg.fill(CGRect(origin: .zero, size: size))

            let cw: CGFloat = 64, ch: CGFloat = 64
            for r in 0..<8 {
                for c in 0..<8 where litGrid[r][c] {
                    let rect = CGRect(x: CGFloat(c) * cw + 9, y: CGFloat(r) * ch + 11, width: cw - 18, height: ch - 22)
                    let isCyan = (r * 7 + c * 3) % 5 == 0
                    let col = isCyan
                        ? UIColor(red: 0.42, green: 0.92, blue: 1.0, alpha: 1)
                        : UIColor(red: 1.0, green: 0.76, blue: 0.42, alpha: 1)
                    cg.setFillColor(col.cgColor)
                    cg.fill(rect)
                }
            }
        }
        return (diffuse, emission)
    }

    private static func makeSidewalkMap() -> UIImage {
        let size = CGSize(width: 256, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.74, green: 0.70, blue: 0.65, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            cg.setStrokeColor(UIColor(red: 0.36, green: 0.33, blue: 0.29, alpha: 0.45).cgColor)
            cg.setLineWidth(3)
            for i in stride(from: 0, through: 256, by: 64) {
                cg.move(to: CGPoint(x: i, y: 0)); cg.addLine(to: CGPoint(x: i, y: 256))
                cg.move(to: CGPoint(x: 0, y: i)); cg.addLine(to: CGPoint(x: 256, y: i))
            }
            cg.strokePath()
        }
    }

    private static func makeSandMap() -> UIImage {
        let size = CGSize(width: 256, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        var rng = SeededRNG()
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor(red: 0.85, green: 0.74, blue: 0.56, alpha: 1).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            for _ in 0..<800 {
                let x = CGFloat(rng.nextFloat() * 256)
                let y = CGFloat(rng.nextFloat() * 256)
                let light = rng.nextFloat() > 0.5
                cg.setFillColor((light ? UIColor(white: 1, alpha: 0.16) : UIColor(red: 0.55, green: 0.42, blue: 0.26, alpha: 0.14)).cgColor)
                cg.fill(CGRect(x: x, y: y, width: 2, height: 2))
            }
        }
    }

    /// Generates a rich sky equirectangular gradient texture for both `scene.background` and PBR `lightingEnvironment`.
    static func makeSkyGradient(for tod: TimeOfDay) -> UIImage {
        let size = CGSize(width: 512, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let colors: [CGColor]
            let locations: [CGFloat]
            switch tod {
            case .sunset:
                colors = [
                    UIColor(red: 0.08, green: 0.14, blue: 0.36, alpha: 1).cgColor,
                    UIColor(red: 0.58, green: 0.26, blue: 0.42, alpha: 1).cgColor,
                    UIColor(red: 1.00, green: 0.54, blue: 0.34, alpha: 1).cgColor,
                    UIColor(red: 0.22, green: 0.16, blue: 0.20, alpha: 1).cgColor
                ]
                locations = [0.0, 0.34, 0.52, 1.0]
            case .noon:
                colors = [
                    UIColor(red: 0.10, green: 0.40, blue: 0.86, alpha: 1).cgColor,
                    UIColor(red: 0.36, green: 0.68, blue: 0.94, alpha: 1).cgColor,
                    UIColor(red: 0.74, green: 0.88, blue: 0.98, alpha: 1).cgColor,
                    UIColor(red: 0.28, green: 0.30, blue: 0.32, alpha: 1).cgColor
                ]
                locations = [0.0, 0.32, 0.52, 1.0]
            case .midnight:
                colors = [
                    UIColor(red: 0.02, green: 0.03, blue: 0.09, alpha: 1).cgColor,
                    UIColor(red: 0.06, green: 0.08, blue: 0.18, alpha: 1).cgColor,
                    UIColor(red: 0.18, green: 0.12, blue: 0.28, alpha: 1).cgColor,
                    UIColor(red: 0.05, green: 0.06, blue: 0.11, alpha: 1).cgColor
                ]
                locations = [0.0, 0.36, 0.52, 1.0]
            }
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: locations) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            // Sun disc & glow
            if tod != .midnight {
                let sunPt = tod == .sunset ? CGPoint(x: 340, y: 122) : CGPoint(x: 240, y: 54)
                let glowCols = [
                    UIColor(red: 1.0, green: 0.95, blue: 0.75, alpha: 0.95).cgColor,
                    UIColor(red: 1.0, green: 0.58, blue: 0.30, alpha: 0.35).cgColor,
                    UIColor.clear.cgColor
                ] as CFArray
                if let rad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowCols, locations: [0, 0.35, 1]) {
                    cg.drawRadialGradient(rad, startCenter: sunPt, startRadius: 4, endCenter: sunPt, endRadius: 56, options: [])
                }
            } else {
                // Twinkling stars
                var rng = SeededRNG()
                cg.setFillColor(UIColor(white: 1, alpha: 0.85).cgColor)
                for _ in 0..<180 {
                    let x = CGFloat(rng.nextFloat() * 512)
                    let y = CGFloat(rng.nextFloat() * 118)
                    let r = CGFloat(0.8 + rng.nextFloat() * 1.4)
                    cg.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
                }
            }
        }
    }
}
