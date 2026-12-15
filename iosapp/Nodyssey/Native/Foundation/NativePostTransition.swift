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
    static let dampingRatio: CGFloat = 0.86
    static let settleDuration: TimeInterval = 0.34

    static func transform(source: CGRect, cornerRadius: CGFloat = 0, destination: CGRect, progress: CGFloat)
        -> (transform: CGAffineTransform, cornerRadius: CGFloat) {
        let p = min(1, max(0, progress))
        guard source.width > 0, source.height > 0,
              destination.width > 0, destination.height > 0,
              source.width.isFinite, source.height.isFinite,
              destination.width.isFinite, destination.height.isFinite,
              source.midX.isFinite, source.midY.isFinite,
              destination.midX.isFinite, destination.midY.isFinite else {
            return (.identity, 0)
        }
        let width = destination.width + (source.width - destination.width) * p
        let height = destination.height + (source.height - destination.height) * p
        let sx = width / destination.width
        let sy = height / destination.height
        let tx = (source.midX - destination.midX) * p
        let ty = (source.midY - destination.midY) * p
        let visualRadius = max(0, cornerRadius) * p
        // CALayer cornerRadius is expressed before the layer transform, so
        // compensate for horizontal scale to keep the visible mask radius.
        let radius = visualRadius > 0 ? visualRadius / max(0.001, sx) : 0
        let transform = CGAffineTransform(translationX: tx, y: ty).scaledBy(x: sx, y: sy)
        return (transform, radius)
    }

    static func progress(transform: CGAffineTransform, source: CGRect, destination: CGRect) -> CGFloat {
        guard destination.width > 0, destination.width.isFinite,
              source.width.isFinite, source.midX.isFinite, destination.midX.isFinite else { return 0 }
        let widthDelta = 1 - source.width / destination.width
        if abs(widthDelta) > 0.001 {
            return min(1, max(0, (1 - transform.a) / widthDelta))
        }
        let translationDelta = source.midX - destination.midX
        if abs(translationDelta) > 0.001 {
            return min(1, max(0, transform.tx / translationDelta))
        }
        return 0
    }
}
