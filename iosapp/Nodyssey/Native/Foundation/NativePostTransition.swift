import Foundation
import CoreGraphics

/// Source geometry captured from the tapped post card, in window coordinates.
/// The post detail transition follows iNod's Zoom navigation transition
/// (MIT, Copyright (c) 2026 chentyke): the destination scales/translates
/// between its full frame and the source card while clipping to the card mask.
struct NativePostTransitionSource: Equatable, Sendable {
    let frame: CGRect
    let cornerRadius: CGFloat

    init(frame: CGRect, cornerRadius: CGFloat) {
        self.frame = frame
        self.cornerRadius = max(0, cornerRadius)
    }
}

/// Pure geometry shared by push, interactive pop and settle animations.
/// Progress is 0 for the full-screen detail and 1 for the source card.
enum NativePostZoom {
    static let duration: TimeInterval = 0.40
    // Dampen the remaining travel to zero at the endpoint without spring overshoot.
    // The first control point removes this fraction of the remaining distance.
    static let dampingRatio: CGFloat = 0.72
    static let departure = CGPoint(x: 1 - dampingRatio, y: dampingRatio)
    static let landing = CGPoint(x: 0.48, y: 1)
    static let settleDuration: TimeInterval = 0.34

    static func transform(source: CGRect, cornerRadius: CGFloat = 0, destination: CGRect, progress: CGFloat)
        -> (transform: CGAffineTransform, clipSize: CGSize, cornerRadius: CGFloat) {
        let p = min(1, max(0, progress))
        guard source.width > 0, source.height > 0,
              destination.width > 0, destination.height > 0,
              source.width.isFinite, source.height.isFinite,
              destination.width.isFinite, destination.height.isFinite,
              source.midX.isFinite, source.midY.isFinite,
              destination.midX.isFinite, destination.midY.isFinite else {
            return (.identity, destination.size, 0)
        }
        let width = destination.width + (source.width - destination.width) * p
        let height = destination.height + (source.height - destination.height) * p
        // Aspect-fill the aperture without resizing the hosted page or its text.
        let scale = max(width / destination.width, height / destination.height)
        let clip = CGSize(width: width / scale, height: height / scale)
        let tx = (source.midX - destination.midX) * p
        let ty = (source.midY - destination.midY) * p
        let visualRadius = max(0, cornerRadius) * p
        let transform = CGAffineTransform(translationX: tx, y: ty).scaledBy(x: scale, y: scale)
        return (transform, clip, visualRadius / scale)
    }

    static func progress(transform: CGAffineTransform, source: CGRect, destination: CGRect,
                         clipSize: CGSize? = nil) -> CGFloat {
        guard destination.width > 0, destination.height > 0, source.width > 0, source.height > 0 else { return 0 }
        let scale = max(source.width / destination.width, source.height / destination.height)
        let delta = 1 - scale
        if abs(delta) > 0.001 {
            return min(1, max(0, (1 - transform.a) / delta))
        }
        let translationDelta = source.midX - destination.midX
        if abs(translationDelta) > 0.001 {
            return min(1, max(0, transform.tx / translationDelta))
        }
        let dy = source.midY - destination.midY
        if abs(dy) > 0.001 { return min(1, max(0, transform.ty / dy)) }
        if let clipSize {
            let dh = destination.height - source.height / scale
            if abs(dh) > 0.001 { return min(1, max(0, (destination.height - clipSize.height) / dh)) }
            let dw = destination.width - source.width / scale
            if abs(dw) > 0.001 { return min(1, max(0, (destination.width - clipSize.width) / dw)) }
        }
        return 0
    }
}
