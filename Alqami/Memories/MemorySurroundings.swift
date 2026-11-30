import CoreImage
import CoreImage.CIFilterBuiltins
import RealityKit
import UIKit

/// What surrounds you once you're inside a memory, so there's no black void beyond the photo:
/// a sky dome and a ground made from the photo's own colours, and warm dust drifting in its light.
extension MemoryScene {
    /// A dome 30 m around the photo's camera, painted with the photo blurred (its sky above, its ground below),
    /// and a soft ground disc that blends the relief into it.
    static func surroundings(for image: CGImage) -> Entity {
        let root = Entity()
        root.name = "surroundings"
        let context = CIContext()
        let source = CIImage(cgImage: image)

        // The dome: the photo stretched around, heavily blurred, so the edges of the relief fade into its colours.
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = source.clampedToExtent()
        blur.radius = Float(max(source.extent.width, source.extent.height) / 18)
        let dim = CIFilter.colorControls()
        dim.inputImage = blur.outputImage?.cropped(to: source.extent)
        dim.brightness = -0.06
        dim.saturation = 1.1
        if let output = dim.outputImage,
           let sky = context.createCGImage(output.transformed(by: CGAffineTransform(scaleX: 512 / output.extent.width, y: 256 / output.extent.height)),
                                           from: CGRect(x: 0, y: 0, width: 512, height: 256)),
           let texture = try? TextureResource.generate(from: sky, options: .init(semantic: .color)) {
            var material = UnlitMaterial()
            material.color = .init(tint: .white, texture: .init(texture))
            material.faceCulling = .front // seen from inside
            let dome = ModelEntity(mesh: .generateSphere(radius: 30), materials: [material])
            dome.position = [0, 1.3, 0]
            // The photo's middle faces the way the photo looked (-z).
            dome.orientation = simd_quatf(angle: .pi / 2, axis: [0, 1, 0])
            root.addChild(dome)
        }

        // The ground: the photo's bottom strip, blurred, as a wide disc at floor level.
        let strip = source.cropped(to: CGRect(x: 0, y: 0, width: source.extent.width, height: source.extent.height * 0.18))
        let groundBlur = CIFilter.gaussianBlur()
        groundBlur.inputImage = strip.clampedToExtent()
        groundBlur.radius = 24
        if let output = groundBlur.outputImage?.cropped(to: strip.extent),
           let ground = context.createCGImage(output.transformed(by: CGAffineTransform(scaleX: 256 / output.extent.width, y: 256 / output.extent.height)),
                                              from: CGRect(x: 0, y: 0, width: 256, height: 256)),
           let texture = try? TextureResource.generate(from: ground, options: .init(semantic: .color)) {
            var material = UnlitMaterial()
            material.color = .init(tint: UIColor(white: 0.85, alpha: 1), texture: .init(texture))
            let disc = ModelEntity(mesh: .generatePlane(width: 40, depth: 40, cornerRadius: 20), materials: [material])
            disc.position = [0, -0.01, -6]
            root.addChild(disc)
        }
        return root
    }

    /// Specks of warm dust floating slowly in the memory's light.
    static func dust() -> Entity {
        var particles = ParticleEmitterComponent()
        particles.emitterShape = .box
        particles.emitterShapeSize = [10, 3, 10]
        particles.birthLocation = .volume
        particles.speed = 0.02
        particles.speedVariation = 0.015
        particles.mainEmitter.birthRate = 60
        particles.mainEmitter.lifeSpan = 9
        particles.mainEmitter.size = 0.006
        particles.mainEmitter.color = .constant(.single(UIColor(red: 1, green: 0.88, blue: 0.62, alpha: 0.85)))
        particles.mainEmitter.blendMode = .additive
        particles.isEmitting = true
        let dust = Entity()
        dust.name = "dust"
        dust.position = [0, 1.4, -4]
        dust.components.set(particles)
        return dust
    }
}
