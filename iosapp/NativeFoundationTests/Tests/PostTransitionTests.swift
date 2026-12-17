import Foundation
import CoreGraphics
import Testing
import NodysseyNativeCore
@testable import NativeFoundation

@Suite @MainActor struct PostTransitionTests {
    @Test func zoomTimingApproachesBothEndpointsWithoutReversing() {
        // Ordered Bézier control points imply monotonic time and travel;
        // a horizontal terminal tangent stops without a spring rebound.
        let a = NativePostZoom.departure, b = NativePostZoom.landing
        #expect(0 < a.x && a.x < b.x && b.x < 1)
        #expect(0 < a.y && a.y < b.y && b.y == 1)
    }

    @Test func detailAspectIsInvariantInBothDirectionsAndOnCancel() {
        let screen = CGRect(x: 0, y: 0, width: 390, height: 844)
        let card = CGRect(x: 18, y: 180, width: 354, height: 132)
        let steps = (0...60).map { CGFloat($0) / 60 }
        for p in Array(steps.reversed()) + steps + steps.prefix(24) + steps.prefix(24).reversed() {
            let t = NativePostZoom.transform(source: card, destination: screen, progress: p).transform
            #expect(t.a == t.d && t.a > 0 && t.b == 0 && t.c == 0)
        }
    }

    @Test func zoomTransformEndpointsMatchFullScreenAndSourceCard() {
        let destination = CGRect(x: 0, y: 0, width: 390, height: 844)
        let source = NativePostTransitionSource(
            frame: CGRect(x: 18, y: 180, width: 354, height: 132),
            cornerRadius: 18)
        let full = NativePostZoom.transform(source: source.frame, cornerRadius: source.cornerRadius, destination: destination, progress: 0)
        #expect(full.transform == .identity)
        #expect(full.cornerRadius == 0)
        let card = NativePostZoom.transform(source: source.frame, cornerRadius: source.cornerRadius, destination: destination, progress: 1)
        #expect(abs(card.transform.a - source.frame.width / destination.width) < 0.0001)
        #expect(card.transform.d == card.transform.a)
        #expect(abs(card.clipSize.height * card.transform.d - source.frame.height) < 0.0001)
        #expect(abs(card.clipSize.width * card.transform.a - source.frame.width) < 0.0001)
        #expect(full.clipSize == destination.size)
        #expect(abs(card.transform.tx - (source.frame.midX - destination.midX)) < 0.0001)
        #expect(abs(card.transform.ty - (source.frame.midY - destination.midY)) < 0.0001)
        // Visible corner radius is the pre-transform radius scaled back to the card.
        #expect(abs(card.cornerRadius * card.transform.a - source.cornerRadius) < 0.0001)
    }

    @Test func zoomProgressRecoversTrackedAndSettledValues() {
        let destination = CGRect(x: 0, y: 0, width: 390, height: 844)
        let source = CGRect(x: 18, y: 180, width: 354, height: 132)
        for value in [CGFloat(0), 0.2, 0.5, 0.8, 1] {
            let transform = NativePostZoom.transform(source: source, destination: destination, progress: value).transform
            let recovered = NativePostZoom.progress(transform: transform, source: source, destination: destination)
            #expect(abs(recovered - value) < 0.0001)
        }
    }

    @Test func zoomTransformClampsProgressAndRejectsEmptyGeometry() {
        let destination = CGRect(x: 0, y: 0, width: 390, height: 844)
        let source = CGRect(x: 18, y: 180, width: 354, height: 132)
        let over = NativePostZoom.transform(source: source, destination: destination, progress: 4)
        let card = NativePostZoom.transform(source: source, destination: destination, progress: 1)
        #expect(abs(over.transform.a - card.transform.a) < 0.0001)
        let empty = NativePostZoom.transform(source: .zero, destination: destination, progress: 1)
        #expect(empty.transform == .identity && empty.cornerRadius == 0)
    }

    @Test func onlyPostDetailKeepsTransitionSource() {
        let source = NativePostTransitionSource(frame: CGRect(x: 1, y: 2, width: 3, height: 4), cornerRadius: 18)
        let post = NativeDestination("PostDetail", ["postId": .integer(1)], transitionSource: source)
        let other = NativeDestination("UserSpace", ["uid": .integer(2)], transitionSource: source)
        #expect(post.transitionSource == source)
        #expect(other.transitionSource == nil)
    }

    @Test func appOpenCarriesCardGeometryWithPostDestination() {
        let app = NativeAppModel(transport: ControlledTransport())
        let source = NativePostTransitionSource(frame: CGRect(x: 18, y: 180, width: 354, height: 132), cornerRadius: 18)
        app.open("PostDetail", ["postId": .integer(4)], postTransitionSource: source)
        #expect(app.homePath.last?.transitionSource == source)
    }
}
