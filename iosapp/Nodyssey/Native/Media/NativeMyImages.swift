import SwiftUI
import Foundation
import NodysseyNativeCore

struct NativeMyImagesLink: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var host = NativeStore()
    @StateObject private var capabilities = NativeStore()

    private var destination: MediaMyImagesDestination {
        MediaMyImagesPolicy.destination(host: host.value, capabilities: capabilities.value)
    }
    private var hostName: String? {
        host.value["siteUrl"]?.string.flatMap { URLComponents(string: $0)?.host }
    }

    var body: some View {
        let destination = destination
        Button {
            switch destination {
            case .gallery(let provider):
                var arguments: [String: JSONValue] = ["provider": .string(provider)]
                if let hostName { arguments["hostName"] = .string(hostName) }
                app.open("ImageHostGallery", arguments)
            case .configure:
                app.open("ImageHost")
            }
        } label: {
            HStack(spacing: NativeUI.Gap.group) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.body).foregroundStyle(.tint)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: NativeUI.Gap.micro) {
                    Text(MediaL.text("myImages"))
                        .font(.body.weight(.medium)).foregroundStyle(.primary)
                    if destination == .configure {
                        Text(MediaL.text("configureHost"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("native.profile.myImages")
        .task(id: app.generation) { await host.observe(app, "imageHost.observe") }
        .task(id: app.generation) { await capabilities.load(app, "settings.capabilities") }
    }
}
