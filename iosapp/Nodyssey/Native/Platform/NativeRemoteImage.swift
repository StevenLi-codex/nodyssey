import SwiftUI
import UIKit
import Photos
import ImageIO
import NodysseyShell

extension NativeAppModel {
    var nativeImageScope: NativeImageScope {
        NativeImageScope(appIdentity: ObjectIdentifier(self),
            identityEpoch: session.nativeString("identityEpoch"),
            boundaryEpoch: privateBoundary.nativeString("identityEpoch"),
            boundaryPhase: privateBoundary.nativeString("phase"), generation: generation,
            site: site.nativeString("current"), siteOrigin: siteOrigin,
            wifiOnly: settings["imagesOnWifiOnly"]?.bool)
    }
}

/// Uses the installed Kotlin image loader (authenticated headers, proxy, cache, SVG workers).
struct NativeRemoteImage: View {
    let url: String
    var aspectFit: Bool = true
    /// Optional pixel target for fixed-size consumers; default uses the display's pixel extent.
    var maxPixel: Int? = nil
    /// The content owner may activate its existing gallery, only after this leaf has loaded.
    var onOpen: (() -> Void)? = nil
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.nativeCardMotionDisabled) private var motionDisabled
    @Environment(\.nativeBlockImage) private var blockImage
    @StateObject private var state = NativeImageState()
    @State private var viewing = false
    private var scope: NativeImageScope { app.nativeImageScope }
    private var targetPixel: Int {
        maxPixel ?? Int((max(UIScreen.main.bounds.width, UIScreen.main.bounds.height) * displayScale).rounded(.up))
    }

    var body: some View {
        if blockImage {
            let key = NativeBlockRatio.Key(scope: scope, url: url)
            NativeBlockImageSlot(key: key, state: state) { leaf }.id(key)
        } else {
            leaf
        }
    }

    private var leaf: some View {
        Group {
            if state.url == url, state.scope == scope, let image = state.image {
                if let onOpen {
                    Button(action: onOpen) { loadedImage(image) }
                        .buttonStyle(.plain)
                        .nativeRichInteractionBoundary(.imageActivation)
                } else {
                    loadedImage(image)
                        .onTapGesture { viewing = true }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { viewing = true }
                        .nativeRichInteractionBoundary(.imageActivation)
                }
            } else if state.url == url, state.scope == scope, state.failure {
                Button { state.load(url, allowMetered: state.deferredForWifi, scope: scope, maxPixel: targetPixel) } label: {
                    Label(state.deferredForWifi ? String(localized: "native_image_load_metered") : String(localized: "native_image_retry"),
                          systemImage: "arrow.clockwise")
                }.buttonStyle(.plain)
                    .nativeRichInteractionBoundary(.imageRetryConsent)
            } else {
                ProgressView().accessibilityLabel(Text("native_image_loading"))
            }
        }
        .onAppear { state.load(url, scope: scope, maxPixel: targetPixel) }
        .onChange(of: url) { value in viewing = false; state.load(value, scope: scope, maxPixel: targetPixel) }
        .onChange(of: scope) { value in viewing = false; state.load(url, scope: value, maxPixel: targetPixel) }
        .onChange(of: targetPixel) { value in state.load(url, scope: scope, maxPixel: value) }
        .onDisappear { state.cancel() }
        .fullScreenCover(isPresented: $viewing) { NativeImageViewer(url: url) }
    }

    private func loadedImage(_ image: UIImage) -> some View {
        NativeImageDisplay(image: image, aspectFit: aspectFit, reduceMotion: reduceMotion || motionDisabled)
            .aspectRatio(state.aspectRatio ?? (image.size.width / max(image.size.height, 1)), contentMode: aspectFit ? .fit : .fill)
            .clipped()
            .contentShape(Rectangle())
            .accessibilityLabel(Text("native_image_viewer_title"))
    }
}

// Layout metadata only. Freeze the initial measurement for the lifetime of
// this slot, including retries. Decoding can inform a later mount, never resize this one.
@MainActor private enum NativeBlockRatio {
    struct Key: Hashable { let scope: NativeImageScope; let url: String }
    static var ratios: [Key: CGFloat] = [:]
}

private struct NativeBlockImageSlot<NativeRemoteLeaf: View>: View {
    typealias Key = NativeBlockRatio.Key
    let key: Key
    @ObservedObject var state: NativeImageState
    let content: NativeRemoteLeaf
    @State private var initialRatio: CGFloat?

    init(key: Key, state: NativeImageState, content: () -> NativeRemoteLeaf) {
        self.key = key
        self.state = state
        self.content = content()
        _initialRatio = State(initialValue: NativeBlockRatio.ratios[key])
    }

    var body: some View {
        Color.clear
            .aspectRatio(initialRatio ?? 1.5, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: initialRatio == nil ? 280 : nil)
            .overlay { content }
            .onChange(of: state.aspectRatio) { _, ratio in
                guard state.scope == key.scope, state.url == key.url,
                      let ratio, ratio.isFinite, ratio > 0 else { return }
                if NativeBlockRatio.ratios.count >= 256 { NativeBlockRatio.ratios.removeAll(keepingCapacity: true) }
                NativeBlockRatio.ratios[key] = ratio
            }
    }
}

/// A gallery destination keeps URL identity stable while paging and zooming.
struct NativeImageGallery: View {
    let urls: [String]
    let destinationID: UUID?
    @State private var index: Int
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.dismiss) private var dismiss

    init(urls: [String], initialIndex: Int = 0, destinationID: UUID? = nil) {
        self.urls = urls
        self.destinationID = destinationID
        _index = State(initialValue: urls.indices.contains(initialIndex) ? initialIndex : 0)
    }
    var body: some View {
        if urls.isEmpty {
            VStack(spacing: NativeUI.Gap.section) {
                NativeEmptyView("native_image_gallery_empty")
                Button("action_close") { close() }.nativePrimaryAction()
            }
        } else {
            TabView(selection: $index) {
                ForEach(Array(urls.enumerated()), id: \.offset) { offset, url in
                    NativeImageViewer(url: url, onClose: { close() }).tag(offset)
                }
            }.tabViewStyle(.page(indexDisplayMode: .automatic))
        }
    }

    private func close() {
        // A real modal gallery still belongs to SwiftUI. A routed gallery is a
        // root-only owned page: its environment dismiss can dismiss an outer sheet.
        guard let destinationID else { dismiss(); return }
        let owner = app.capturePathUpdateOwner()
        Task { @MainActor in
            let stack: NativeAppModel.Stack
            if app.sheet != nil { stack = .sheet }
            else {
                switch app.selectedTab {
                case .home: stack = .home
                case .notifications: stack = .notifications
                case .profile: stack = .profile
                }
            }
            // Retained/hidden galleries must not remove a newer route above them,
            // and a queued action must not cross a navigation/identity change.
            guard owner == app.capturePathUpdateOwner(),
                  app.path(for: stack).last?.id == destinationID else { return }
            await app.dismissDestination(destinationID)
        }
    }
}

struct NativeImageViewer: View {
    let url: String
    var onClose: (() -> Void)? = nil
    @EnvironmentObject private var app: NativeAppModel
    private var scope: NativeImageScope { app.nativeImageScope }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.nativeCardMotionDisabled) private var motionDisabled
    @StateObject private var state = NativeImageState()
    @State private var sharing = false
    @State private var browsing = false
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Group {
                if state.url == url, state.scope == scope, let image = state.image {
                    NativeZoomImage(image: image, onDismiss: { close() }, reduceMotion: reduceMotion || motionDisabled)
                        .nativeRichInteractionBoundary(.imageZoom)
                } else if state.scope == scope, state.failure {
                    Button(state.deferredForWifi ? String(localized: "native_image_load_metered") : String(localized: "native_image_retry")) {
                        state.load(url, allowMetered: state.deferredForWifi, scope: scope)
                    }
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemBackground))
            .navigationTitle(Text("native_image_viewer_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action_close") { close() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { browsing = true } label: { Label("action_open_in_browser", systemImage: "safari") }
                        .disabled(!NativePlatform.shared.isExternalBrowserUrl(url: url) || saving)
                    Button { sharing = true } label: { Label("action_share", systemImage: "square.and.arrow.up") }
                        .disabled(state.scope != scope || state.image == nil || saving)
                    Button { save() } label: {
                        if saving { ProgressView() } else { Label("viewer_save", systemImage: "square.and.arrow.down") }
                    }.disabled(state.scope != scope || state.data == nil || saving)
                }
            }
            .sheet(isPresented: $sharing) {
                if state.scope == scope, let image = state.image { NativeShare(items: [image]) }
            }
            .sheet(isPresented: $browsing) {
                if let target = URL(string: url) { NativeExternalBrowser(url: target) }
            }
            .alert(Text("native_image_viewer_title"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("action_done", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
        }
        .onAppear { state.load(url, scope: scope) }
        .onChange(of: url) { value in sharing = false; browsing = false; state.load(value, scope: scope) }
        .onChange(of: scope) { value in
            sharing = false; browsing = false
            state.load(url, scope: value)
        }
        .onDisappear { state.cancel() }
    }

    private func close() {
        if let onClose { onClose() }
        else { dismiss() }
    }

    private func save() {
        guard !saving, state.scope == scope, let data = state.data, state.url == url else { return }
        let acceptedScope = scope
        saving = true
        Task { @MainActor in
            defer { saving = false }
            // Called only by the explicit Save button. Never requests read-library permission.
            let permission = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard app.nativeImageScope == acceptedScope else { return }
            guard permission == .authorized || permission == .limited else {
                message = String(localized: "viewer_save_no_permission")
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
                }
                message = String(localized: "viewer_saved")
            } catch {
                message = String(localized: "viewer_save_failed")
            }
        }
    }
}

private struct NativeImageDisplay: UIViewRepresentable {
    let image: UIImage
    let aspectFit: Bool
    let reduceMotion: Bool
    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }
    func updateUIView(_ view: UIImageView, context: Context) {
        view.contentMode = aspectFit ? .scaleAspectFit : .scaleAspectFill
        view.clipsToBounds = true
        // A displayed animated UIImage can retain its animation presentation after stopAnimating.
        // Break that presentation before asking the existing helper for its still frame.
        if reduceMotion, view.image?.images != nil { view.stopAnimating(); view.image = nil }
        NativeImagePlayback.update(view, image: image, reduceMotion: reduceMotion)
    }
}

// Geometry/admission logic is platform-free so the actual UI policy can run on the Mac test host.
enum NativeImageGesturePolicy {
    static func isZoomed(_ scale: CGFloat, minimum: CGFloat) -> Bool { scale > minimum + 0.01 }

    static func shouldDismiss(translationY: CGFloat, scale: CGFloat, minimum: CGFloat) -> Bool {
        !isZoomed(scale, minimum: minimum) && abs(translationY) > 120
    }

    static func zoomRect(tap: CGPoint, viewport: CGSize, scale: CGFloat) -> CGRect {
        let size = CGSize(width: viewport.width / scale, height: viewport.height / scale)
        let origin = CGPoint(x: tap.x - size.width / CGFloat(2), y: tap.y - size.height / CGFloat(2))
        return CGRect(origin: origin, size: size)
    }

    static func canBeginDismiss(scale: CGFloat, minimum: CGFloat, velocity: CGPoint,
                                locationX: CGFloat, width: CGFloat, touches: Int) -> Bool {
        !isZoomed(scale, minimum: minimum) && touches == 1 &&
            abs(velocity.y) > abs(velocity.x) * 1.2 &&
            locationX > 24 && locationX < width - 24
    }
}

private struct NativeZoomImage: UIViewRepresentable {
    let image: UIImage
    var onDismiss: () -> Void
    let reduceMotion: Bool
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIScrollView {
        let scroll = ViewerScrollView()
        scroll.delegate = context.coordinator
        scroll.minimumZoomScale = 1
        scroll.maximumZoomScale = 6
        scroll.bouncesZoom = true
        let imageView = context.coordinator.imageView
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = String(localized: "native_image_zoom_hint")
        imageView.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            imageView.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.doubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)
        let drag = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.drag(_:)))
        drag.maximumNumberOfTouches = 1
        drag.delegate = context.coordinator
        scroll.addGestureRecognizer(drag)
        scroll.dismissPan = drag
        scroll.panGestureRecognizer.require(toFail: drag)
        return scroll
    }
    func updateUIView(_ scroll: UIScrollView, context: Context) {
        context.coordinator.onDismiss = onDismiss
        if reduceMotion && !context.coordinator.reduceMotion {
            // UIKit animation is outside SwiftUI transactions. Stop an old reset/zoom locally.
            scroll.layer.removeAllAnimations()
            scroll.transform = .identity
            scroll.setZoomScale(scroll.zoomScale, animated: false)
        }
        context.coordinator.reduceMotion = reduceMotion
        if context.coordinator.sourceImage !== image {
            scroll.transform = .identity
            scroll.setZoomScale(1, animated: false)
            context.coordinator.sourceImage = image
        }
        if reduceMotion, context.coordinator.imageView.image?.images != nil {
            context.coordinator.imageView.stopAnimating()
            context.coordinator.imageView.image = nil
        }
        NativeImagePlayback.update(context.coordinator.imageView, image: image, reduceMotion: reduceMotion)
    }
    // UIScrollView owns pinch/pan. SwiftUI's page TabView offers no per-page gesture arbitration
    // on iOS 16; fail dependencies let its ancestor pager win only when our zoom pan fails.
    // Never replace a system gesture delegate or disable a navigation edge-back recognizer.
    final class ViewerScrollView: UIScrollView {
        weak var dismissPan: UIPanGestureRecognizer?
        override func layoutSubviews() {
            super.layoutSubviews()
            var ancestor = superview
            while let view = ancestor {
                if let pager = view as? UIScrollView {
                    pager.panGestureRecognizer.require(toFail: panGestureRecognizer)
                    if let dismissPan { pager.panGestureRecognizer.require(toFail: dismissPan) }
                }
                for edge in view.gestureRecognizers ?? [] where edge is UIScreenEdgePanGestureRecognizer {
                    panGestureRecognizer.require(toFail: edge)
                    dismissPan?.require(toFail: edge)
                }
                ancestor = view.superview
            }
        }
        override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            if gestureRecognizer === panGestureRecognizer,
               !NativeImageGesturePolicy.isZoomed(zoomScale, minimum: minimumZoomScale) { return false }
            return super.gestureRecognizerShouldBegin(gestureRecognizer)
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        let imageView = UIImageView()
        var sourceImage: UIImage?
        var onDismiss: () -> Void = {}
        var reduceMotion = false
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let scroll = pan.view as? UIScrollView else { return false }
            guard !scroll.isZooming else { return false }
            return NativeImageGesturePolicy.canBeginDismiss(
                scale: scroll.zoomScale, minimum: scroll.minimumZoomScale,
                velocity: pan.velocity(in: scroll), locationX: pan.location(in: scroll).x - scroll.bounds.minX,
                width: scroll.bounds.width, touches: pan.numberOfTouches)
        }

        @objc func doubleTap(_ tap: UITapGestureRecognizer) {
            guard let scroll = tap.view as? UIScrollView, !scroll.isZooming else { return }
            if NativeImageGesturePolicy.isZoomed(scroll.zoomScale, minimum: scroll.minimumZoomScale) {
                scroll.setZoomScale(scroll.minimumZoomScale, animated: !reduceMotion)
            } else {
                // UIScrollView expects this rectangle in the zoomed view's coordinate system.
                let rect = NativeImageGesturePolicy.zoomRect(tap: tap.location(in: imageView),
                    viewport: scroll.bounds.size, scale: min(2.5, scroll.maximumZoomScale))
                scroll.zoom(to: rect, animated: !reduceMotion)
            }
        }

        @objc func drag(_ pan: UIPanGestureRecognizer) {
            guard let scroll = pan.view as? UIScrollView else { return }
            let distance = pan.translation(in: scroll.superview).y
            switch pan.state {
            case .began, .changed:
                // Translation uses the stationary parent; transforming the recognizer's view
                // must not feed its own movement back into the next translation sample.
                if !reduceMotion { scroll.transform = CGAffineTransform(translationX: 0, y: distance) }
            case .ended:
                let shouldDismiss = NativeImageGesturePolicy.shouldDismiss(
                    translationY: distance, scale: scroll.zoomScale, minimum: scroll.minimumZoomScale)
                reset(scroll)
                if shouldDismiss { onDismiss() }
            case .cancelled, .failed:
                reset(scroll)
            default: break
            }
        }

        private func reset(_ scroll: UIScrollView) {
            if reduceMotion { scroll.transform = .identity }
            else { UIView.animate(withDuration: 0.2) { scroll.transform = .identity } }
        }
    }
}
