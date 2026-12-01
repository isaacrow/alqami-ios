import CoreImage
import CoreImage.CIFilterBuiltins
import CoreML
import Foundation
import QuartzCore

/// Reality mode's renderer, after Tesla's "Reality View" (a ~1B-parameter diffusion model that redraws the car's
/// surroundings from camera features, feeding each output back in with noise so frames stay steady).
///
/// On iPhone the same loop runs any image-to-image Core ML model on the Neural Engine:
///   camera frame (+ LiDAR depth) (+ the model's previous output) (+ a strength value) → a redrawn frame.
/// The model's inputs are found by name and type, so a model only has to follow the contract in
/// docs/REALITY_MODE.md. With no model installed, a Core Image "time lens" look runs instead, and says so.
///
/// Frames are dropped while the model is busy, so the camera never lags; the measured rate is shown, not promised.
nonisolated final class NeuralRealityEngine: @unchecked Sendable {
    struct Stats: Sendable, Equatable {
        var framesPerSecond: Double = 0
        var milliseconds: Double = 0
        var usingModel = false
        var modelName: String?
    }

    struct Frame: @unchecked Sendable {
        let image: CGImage
        let stats: Stats
    }

    static let modelFileName = "AlqamiReality.mlmodelc"

    private let lock = NSLock()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var model: MLModel?
    private var modelName: String?
    private var imageInput: (name: String, constraint: MLImageConstraint)?
    private var previousInput: (name: String, constraint: MLImageConstraint)?
    private var depthInput: (name: String, constraint: MLImageConstraint)?
    private var strengthInput: String?
    private var outputName: String?
    private var previous: CIImage?
    private var busy = false
    private var times: [CFTimeInterval] = []
    private var lastFinish: CFTimeInterval = 0
    private var fps: Double = 0

    /// 0...1: how strongly the model reimagines the scene (for models with a "strength" input), and how much of
    /// the previous frame is kept for steadiness otherwise.
    var strength: Double {
        get { lock.withLock { _strength } }
        set { lock.withLock { _strength = newValue } }
    }
    private var _strength = 0.6

    static var installedURL: URL {
        let support = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return support.appending(path: modelFileName, directoryHint: .isDirectory)
    }

    /// Loads the bundled model, or one the visitor installed. Returns its name, or nil for the built-in look.
    @discardableResult
    func loadModel() -> String? {
        let bundled = Bundle.main.url(forResource: "AlqamiReality", withExtension: "mlmodelc")
        let installed = FileManager.default.fileExists(atPath: Self.installedURL.path()) ? Self.installedURL : nil
        guard let url = installed ?? bundled else { return nil }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndNeuralEngine
        guard let model = try? MLModel(contentsOf: url, configuration: configuration) else { return nil }
        adopt(model, name: model.modelDescription.metadata[.description] as? String ?? url.deletingPathExtension().lastPathComponent)
        return lock.withLock { modelName }
    }

    /// Compiles an .mlmodel or .mlpackage and keeps it as the Reality mode model.
    func install(from source: URL) async throws -> String? {
        let compiled = try await MLModel.compileModel(at: source)
        try? FileManager.default.removeItem(at: Self.installedURL)
        try FileManager.default.copyItem(at: compiled, to: Self.installedURL)
        return loadModel()
    }

    func removeInstalledModel() {
        try? FileManager.default.removeItem(at: Self.installedURL)
        lock.withLock {
            model = nil
            modelName = nil
            previous = nil
        }
        loadModel()
    }

    private func adopt(_ model: MLModel, name: String) {
        let inputs = model.modelDescription.inputDescriptionsByName
        var images: [(String, MLImageConstraint)] = inputs.compactMap { name, description in
            description.imageConstraint.map { (name, $0) }
        }
        images.sort { $0.0 < $1.0 }
        func take(_ keywords: [String]) -> (name: String, constraint: MLImageConstraint)? {
            guard let index = images.firstIndex(where: { image in keywords.contains { image.0.lowercased().contains($0) } }) else { return nil }
            return images.remove(at: index)
        }
        let previous = take(["previous", "prev", "last"])
        let depth = take(["depth"])
        let image = take(["image", "camera", "input", "frame"]) ?? (images.isEmpty ? nil : images.removeFirst())
        let strength = inputs.first { name, description in
            name.lowercased().contains("strength") && (description.type == .double || description.type == .multiArray)
        }?.key
        let output = model.modelDescription.outputDescriptionsByName.first { $0.value.type == .image }?.key

        lock.withLock {
            guard let image, let output else { self.model = nil; return }
            self.model = model
            self.modelName = name
            self.imageInput = image
            self.previousInput = previous
            self.depthInput = depth
            self.strengthInput = strength
            self.outputName = output
            self.previous = nil
        }
    }

    // MARK: Frames

    /// True when a new frame can be taken (the last one is done).
    func isReady() -> Bool { lock.withLock { !busy } }

    /// Redraws one camera frame. `camera` and `depth` come straight from ARKit (landscape sensor orientation).
    func render(camera: CVPixelBuffer, depth: CVPixelBuffer?) -> Frame? {
        let started = CACurrentMediaTime()
        let state: (MLModel?, Double) = lock.withLock {
            busy = true
            return (model, _strength)
        }
        defer { lock.withLock { busy = false } }

        // Portrait: the sensor image is turned right.
        let input = CIImage(cvPixelBuffer: camera).oriented(.right)
        let output: CIImage
        if let model = state.0, let redrawn = predict(model, camera: input, depth: depth, strength: state.1) {
            output = redrawn
        } else {
            output = Self.timeLens(input, strength: state.1)
        }

        // Temporal steadiness, as Tesla does by conditioning on the previous output: models that take the previous
        // frame get it as an input; for others the new frame is blended over the last one.
        let steady: CIImage = lock.withLock {
            defer { previous = output }
            guard previousInput == nil, let previous, previous.extent == output.extent else { return output }
            return output.applyingFilter("CIDissolveTransition", parameters: [
                kCIInputTargetImageKey: previous, kCIInputTimeKey: 0.35,
            ]).cropped(to: output.extent)
        }
        guard let image = context.createCGImage(steady, from: steady.extent) else { return nil }

        let finished = CACurrentMediaTime()
        let stats: Stats = lock.withLock {
            times.append(finished - started)
            if times.count > 20 { times.removeFirst() }
            if lastFinish > 0 { fps = fps * 0.8 + 0.2 / max(0.001, finished - lastFinish) }
            lastFinish = finished
            return Stats(framesPerSecond: fps, milliseconds: times.reduce(0, +) / Double(times.count) * 1000,
                         usingModel: model != nil, modelName: modelName)
        }
        return Frame(image: image, stats: stats)
    }

    private func predict(_ model: MLModel, camera: CIImage, depth: CVPixelBuffer?, strength: Double) -> CIImage? {
        let names = lock.withLock { (imageInput, previousInput, depthInput, strengthInput, outputName, previous) }
        guard let imageInput = names.0, let outputName = names.4,
              let cameraImage = context.createCGImage(camera, from: camera.extent) else { return nil }
        var features: [String: MLFeatureValue] = [:]
        guard let value = try? MLFeatureValue(cgImage: cameraImage, constraint: imageInput.constraint, options: nil) else { return nil }
        features[imageInput.name] = value

        if let previousInput = names.1 {
            let source = names.5 ?? camera
            if let cg = context.createCGImage(source, from: source.extent),
               let value = try? MLFeatureValue(cgImage: cg, constraint: previousInput.constraint, options: nil) {
                features[previousInput.name] = value
            }
        }
        if let depthInput = names.2, let depth {
            let depthImage = CIImage(cvPixelBuffer: depth).oriented(.right)
            if let cg = context.createCGImage(depthImage, from: depthImage.extent),
               let value = try? MLFeatureValue(cgImage: cg, constraint: depthInput.constraint, options: nil) {
                features[depthInput.name] = value
            }
        }
        if let strengthInput = names.3 {
            if let array = try? MLMultiArray(shape: [1], dataType: .float32) {
                array[0] = NSNumber(value: strength)
                features[strengthInput] = MLFeatureValue(multiArray: array)
            }
        }

        guard let provider = try? MLDictionaryFeatureProvider(dictionary: features),
              let result = try? model.prediction(from: provider),
              let buffer = result.featureValue(for: outputName)?.imageBufferValue else { return nil }
        // Back to the camera's size so it lines up with the AR view underneath.
        let out = CIImage(cvPixelBuffer: buffer)
        let scale = CGAffineTransform(scaleX: camera.extent.width / out.extent.width, y: camera.extent.height / out.extent.height)
        return out.transformed(by: scale)
    }

    /// The built-in look with no AI model: a golden-hour restoration grade — warm light, richer colour, lifted
    /// shadows, a soft glow — whose strength follows the slider. An honest placeholder, labelled as such on screen.
    static func timeLens(_ image: CIImage, strength: Double = 0.6) -> CIImage {
        let s = Float(min(max(strength, 0), 1))
        let warm = CIFilter.temperatureAndTint()
        warm.inputImage = image
        warm.neutral = CIVector(x: 6500, y: 0)
        warm.targetNeutral = CIVector(x: CGFloat(6500 - 1700 * s), y: CGFloat(8 * s))
        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = warm.outputImage
        vibrance.amount = 0.45 * s
        let shadows = CIFilter.highlightShadowAdjust()
        shadows.inputImage = vibrance.outputImage
        shadows.shadowAmount = 0.35 * s
        shadows.highlightAmount = 1 - 0.15 * s
        let sharpen = CIFilter.sharpenLuminance()
        sharpen.inputImage = shadows.outputImage
        sharpen.sharpness = 0.35
        let bloom = CIFilter.bloom()
        bloom.inputImage = sharpen.outputImage
        bloom.radius = 9
        bloom.intensity = 0.22 * s
        let vignette = CIFilter.vignette()
        vignette.inputImage = bloom.outputImage
        vignette.radius = 2.2
        vignette.intensity = 0.25 * s
        return (vignette.outputImage ?? image).cropped(to: image.extent)
    }
}
