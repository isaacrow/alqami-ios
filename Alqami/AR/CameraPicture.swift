import ARKit
import Combine
import CoreImage
import Observation
import RealityKit
import SwiftUI
import UIKit

/// The camera picture, drawn by the app itself behind a see-through AR view, for every AR screen.
///
/// On the owner's iPhone, RealityKit's own camera background stays black while the camera itself works (Reality mode,
/// which draws the camera itself, always showed it). So the AR view pool makes each AR view see-through and this
/// draws the session's latest camera frame behind it, about 30 times a second, upright for a portrait screen.
@Observable
final class CameraPicture {
    static let shared = CameraPicture()

    private(set) var image: UIImage?

    @ObservationIgnored private weak var view: ARView?
    @ObservationIgnored private var updates: (any Cancellable)?
    @ObservationIgnored private let renderer = CameraFrameRenderer()

    /// True once this screen fell back to drawing the camera itself.
    private(set) var drawing = false

    /// Watches the screen: RealityKit's own camera feed is used (it's the stable one: no lag between the picture and
    /// the models). Only if it shows black while the camera sees light does this take over and draw the picture.
    func attach(_ view: ARView) {
        detach()
        self.view = view
        Task { [weak self, weak view] in
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(200))
                if view?.session.currentFrame != nil { break }
            }
            try? await Task.sleep(for: .milliseconds(1200))
            guard let self, let view, self.view === view, let frame = view.session.currentFrame,
                  FrameMeter.brightness(frame.capturedImage) > 0.08 else { return }
            let shown = await withCheckedContinuation { (done: CheckedContinuation<Double, Never>) in
                view.snapshot(saveToHDR: false) { image in done.resume(returning: image.map(Self.brightness) ?? -1) }
            }
            if shown >= 0, shown < 0.03 { self.takeOver(view) }
        }
    }

    private func takeOver(_ view: ARView) {
        drawing = true
        view.environment.background = .color(.clear)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.layer.isOpaque = false
        updates = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() }
    }

    private static func brightness(_ image: UIImage) -> Double {
        guard let cg = image.cgImage else { return -1 }
        var pixels = [UInt8](repeating: 0, count: 64 * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: 8, height: 8))
            return true
        }
        guard drawn else { return -1 }
        var sum = 0
        for i in 0..<64 { sum += Int(pixels[i * 4]) + Int(pixels[i * 4 + 1]) + Int(pixels[i * 4 + 2]) }
        return Double(sum) / (64 * 3 * 255)
    }

    /// Stops drawing, if this view is the one being drawn for.
    func detach(from view: ARView) {
        if self.view === view { detach() }
    }

    func detach() {
        updates?.cancel()
        updates = nil
        view = nil
        image = nil
        drawing = false
    }

    private func tick() {
        guard let frame = view?.session.currentFrame else { return }
        // Warm iPhone: about half as many pictures.
        if ThermalGuard.isHot, Int(frame.timestamp * 30) % 2 == 0 { return }
        let buffer = UncheckedBuffer(buffer: frame.capturedImage)
        renderer.render(buffer, at: frame.timestamp) { [weak self] picture in
            Task { @MainActor in
                guard let self, self.view != nil else { return }
                self.image = UIImage(cgImage: picture)
            }
        }
    }
}

nonisolated struct UncheckedBuffer: @unchecked Sendable {
    let buffer: CVPixelBuffer
}

/// Turns camera frames into upright images off the main thread, one at a time, at most 30 a second.
nonisolated final class CameraFrameRenderer: @unchecked Sendable {
    private let queue = DispatchQueue(label: "net.alqami.camera-picture", qos: .userInteractive)
    private let context = CIContext()
    private let lock = NSLock()
    private var busy = false
    private var last: TimeInterval = 0

    func render(_ frame: UncheckedBuffer, at time: TimeInterval, done: @escaping @Sendable (CGImage) -> Void) {
        let go = lock.withLock { () -> Bool in
            guard !busy, time - last >= 1.0 / 30 else { return false }
            busy = true
            last = time
            return true
        }
        guard go else { return }
        queue.async { [self] in
            defer { lock.withLock { busy = false } }
            let image = CIImage(cvPixelBuffer: frame.buffer).oriented(.right)
            let scale = min(1, 1170 / image.extent.width)
            let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            if let picture = context.createCGImage(scaled, from: scaled.extent) { done(picture) }
        }
    }
}

/// The shared camera picture, filling the screen like the camera view does.
struct CameraPictureLayer: View {
    var body: some View {
        // Filling the screen without growing past it: a picture larger than the screen would widen the whole AR
        // screen and push its panels and buttons off the edges.
        GeometryReader { geometry in
            if let image = CameraPicture.shared.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

extension View {
    /// An AR camera view: full screen, and always drawn left-to-right (the app's Arabic right-to-left layout must not
    /// mirror the camera's own view; the panels on top stay right-to-left).
    /// The camera picture is drawn behind it by the app itself (see `CameraPicture`).
    func arSurface() -> some View {
        ZStack {
            CameraPictureLayer()
            environment(\.layoutDirection, .leftToRight).ignoresSafeArea()
        }
        .overlay(alignment: .bottom) { WarmNotice() }
        .onAppear { DwellLog.count("ar.open") }
    }
}
