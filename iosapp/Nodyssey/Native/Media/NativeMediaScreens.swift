import SwiftUI
import NodysseyNativeCore

@MainActor enum NativeMediaScreens {
    static func make(destination: NativeDestination) -> AnyView? {
        let args = destination.arguments
        switch destination.route {
        case "ImageHost": return AnyView(NativeImageHostScreen())
        case "ImageHostGallery":
            guard let provider = args["provider"]?.string, !provider.isEmpty else { return invalid() }
            return AnyView(NativeImageHostGalleryScreen(provider: provider,
                testsConnection: args["testConnection"]?.bool == true,
                hostName: args["hostName"]?.string))
        case "StickerManage": return AnyView(NativeStickerManageScreen())
        case "StickerGroup":
            guard let key = args["key"]?.string else { return invalid() }
            return AnyView(NativeStickerGroupScreen(key: key))
        case "StickerSources": return AnyView(NativeStickerSourcesScreen())
        case "StickerAdd": return AnyView(NativeStickerAddScreen(tab: args["tab"]?.string ?? "LINK", source: args["source"]?.string))
        case "ImageViewer":
            guard let values = args["urls"]?.array, !values.isEmpty, values.allSatisfy({ $0.string != nil }) else { return invalid() }
            let urls = values.compactMap(\.string)
            let index = args["index"]?.int ?? 0
            guard index >= 0, index < Int64(urls.count) else { return invalid() }
            return AnyView(NativeImageGallery(urls: urls, initialIndex: Int(index), destinationID: destination.id))
        case "Web":
            guard let url = args["url"]?.string else { return invalid() }
            let goal: NativeBrowserGoal
            switch args["goal"]?.string ?? "SIGN_IN" {
            case "SIGN_IN": goal = .login
            case "ONE_TAP_SIGN_IN": goal = .oneTapLogin
            case "CHALLENGE": goal = .challenge
            case "MANAGE": goal = .manage
            case "TELEGRAM_BIND": goal = .telegramBind
            default: return invalid()
            }
            return AnyView(NativeBrowser(url: url, title: args["title"]?.string ?? MediaL.text("browser"), goal: goal))
        default: return nil
        }
    }
    private static func invalid() -> AnyView {
        AnyView(NativeFailureView(failure: NativeFailure(code: "INVALID_ARGUMENT", message: "Invalid media destination.")))
    }
}

struct NativeImageHostScreen: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var capabilities = NativeStore()
    @StateObject private var current = NativeStore()
    @State private var provider: String?
    @State private var choosingProvider = false
    @State private var retry = 0
    private var providers: [MediaRows] { MediaRows.from(capabilities.value["imageHosts"]?.array ?? [], key: "provider") }
    var body: some View {
        VStack(spacing: 0) {
            let failure = capabilities.failure ?? current.failure
            if let failure { NativeFailureView(failure: failure, retry: { retry += 1 }) }
            if capabilities.hasValue && current.hasValue && providers.isEmpty && failure == nil {
                NativeEmptyView(CT("empty"))
            } else if !providers.isEmpty && current.hasValue {
                let active = current.value["provider"]?.string
                HStack(spacing: NativeUI.Gap.group) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.title3).foregroundStyle(.tint)
                        .frame(width: 38, height: 38)
                        .background(NativeUI.accent.opacity(NativeUI.tintFill), in: RoundedRectangle(cornerRadius: NativeUI.Radius.tile))
                    VStack(alignment: .leading, spacing: NativeUI.Gap.micro) {
                        Text(active.map { MediaL.text($0) } ?? MediaL.text("hosts"))
                            .font(.headline)
                        Text(active == nil ? MediaL.text("notConfigured") : MediaL.text("selected"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, NativeFeedLayout.horizontalInset)
                .padding(.top, NativeUI.Gap.section).padding(.bottom, NativeUI.Gap.compact)

                Button {
                    choosingProvider = true
                } label: {
                    HStack {
                        Text(MediaL.text("provider")).foregroundStyle(.primary)
                        Spacer()
                        if let selected = provider ?? active {
                            Text(MediaL.text(selected)).foregroundStyle(.secondary)
                        }
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: NativeUI.Radius.block))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, NativeFeedLayout.horizontalInset)
                if let selected = provider ?? active,
                   let capability = providers.first(where: { $0.id == selected }) {
                    MediaHostConfiguration(provider: selected, capability: capability.value,
                                           selected: active == selected).id(selected)
                }
            } else if failure == nil {
                HStack(spacing: NativeUI.Gap.group) {
                    NativeSkeletonBar(width: 38, height: 38)
                    VStack(alignment: .leading, spacing: NativeUI.Gap.micro) {
                        NativeSkeletonBar(width: 130, height: 20)
                        NativeSkeletonBar(width: 76, height: 14)
                    }
                    Spacer()
                }.padding(.horizontal, NativeFeedLayout.horizontalInset)
                    .padding(.top, NativeUI.Gap.section).padding(.bottom, NativeUI.Gap.compact)
                NativeSkeletonBar(height: 48).padding(.horizontal, NativeFeedLayout.horizontalInset)
                NativeCardForm { MediaHostFieldsSkeleton() }
            }
        }
        .sheet(isPresented: $choosingProvider) {
            NavigationStack {
                List {
                    Section {
                        ForEach(providers) { row in
                            let isSelected = row.id == (provider ?? current.value["provider"]?.string)
                            Button {
                                provider = row.id
                                choosingProvider = false
                            } label: {
                                HStack(spacing: NativeUI.Gap.group) {
                                    VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                                        Text(MediaL.text(row.id)).foregroundStyle(.primary)
                                        Text(MediaL.text(row.value["browsable"]?.bool == true ? "providerGallery" : "providerUploadOnly"))
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    if isSelected { Image(systemName: "checkmark").foregroundStyle(.tint).accessibilityHidden(true) }
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                        }
                    } header: {
                        Text(MediaL.text("chooseProviderTitle"))
                    } footer: {
                        Text(MediaL.text("providerGalleryHelp"))
                    }
                }
                #if os(iOS)
                .listStyle(.insetGrouped)
                #endif
                .navigationTitle(MediaL.text("provider"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(MediaL.text("close")) { choosingProvider = false }
                    }
                }
            }
        }
        .navigationTitle(MediaL.text("hosts"))
        .task(id: "\(app.generation)-\(retry)") { await capabilities.load(app, "settings.capabilities") }
        .task(id: "\(app.generation)-\(retry)") { await current.observe(app, "imageHost.observe") }
    }
}

private struct MediaHostFieldsSkeleton: View {
    var custom = false
    var endpoint = true
    var body: some View {
        Section {
            ForEach(0..<(custom ? 8 : endpoint ? 2 : 1), id: \.self) { _ in
                HStack(spacing: NativeUI.Gap.section) {
                    NativeSkeletonBar(width: 76)
                    NativeSkeletonBar(height: 22)
                }.frame(minHeight: NativeUI.rowHeight)
            }
        } header: { NativeSkeletonBar(width: 90, height: 12) }
        Section {
            NativeSkeletonBar(height: NativeUI.rowHeight)
            NativeSkeletonBar(height: NativeUI.rowHeight)
        }
    }
}

private struct MediaHostConfiguration: View {
    let provider: String
    let capability: JSONValue
    let selected: Bool
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var store = NativeStore()
    @StateObject private var action = MediaAction()
    @State private var draft: MediaHostDraft?
    @State private var showDisconnect = false
    @State private var clearConfirmation = false
    @State private var retry = 0
    private var hostName: String? {
        store.value["siteUrl"]?.string.flatMap { URLComponents(string: $0)?.host }
    }

    var body: some View {
        NativeCardForm {
            if let failure = store.failure { NativeFailureView(failure: failure, retry: { retry += 1 }) }
            if draft == nil && store.failure == nil {
                MediaHostFieldsSkeleton(custom: provider == "CUSTOM", endpoint: capability["needsSiteUrl"]?.bool == true)
            }
            if draft != nil {
                if provider == "CUSTOM" {
                    Section {
                        Text(MediaL.text("uploadOnly"))
                            .font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 4)
                    }
                }
                Section {
                    if capability["needsSiteUrl"]?.bool == true {
                        configurationField("endpoint", \.siteURL).textContentType(.URL)
                    }
                    MediaSecretField(title: "token", saved: store.value["hasToken"]?.bool == true, edit: secret(\.token))
                    if provider == "CUSTOM" {
                        configurationField("fileField", \.fileField)
                        configurationField("headerName", \.headerName)
                        MediaSecretField(title: "headerValue", saved: store.value["custom"]?["hasHeaderValue"]?.bool == true, edit: secret(\.headerValue))
                        MediaSecretField(title: "formFields", saved: store.value["custom"]?["hasFormFields"]?.bool == true, edit: secret(\.formFields))
                        Text(MediaL.text("formFieldsHelp")).font(.caption).foregroundStyle(.secondary)
                        configurationField("urlPath", \.urlPath)
                        configurationField("urlPrefix", \.urlPrefix)
                    }
                } header: {
                    Text(MediaL.text(provider == "CUSTOM" ? "uploadAPI" : "configuration"))
                } footer: {
                    if provider == "CUSTOM" { Text(MediaL.text("urlPathHelp")) }
                    Text(MediaL.text("saveNotTest"))
                }.disabled(action.busy)
                Section {
                    Label(MediaL.text(store.value["isConfigured"]?.bool == true ? "configured" : "notConfigured"), systemImage: store.value["isConfigured"]?.bool == true ? "checkmark.shield" : "exclamationmark.shield")
                    if let problem = store.value["problem"]?.string { Text(MediaL.text("problem") + ": " + problem).font(.caption) }
                    if !selected {
                        Button(MediaL.text("selectHost")) { action.request(app, "imageHost.select", ["provider": .string(provider)], refresh: "imageHost.get") }
                    }
                }.disabled(action.busy)

                // The artboard stacks its three actions under the form, primary
                // filled, test neutral, disconnect as plain red text.
                Section {
                    Button {
                        if draft?.token == .clear || draft?.headerValue == .clear || draft?.formFields == .clear { clearConfirmation = true }
                        else { save() }
                    } label: {
                        HStack(spacing: NativeUI.Gap.compact) {
                            if action.busy { ProgressView().controlSize(.small) }
                            Text(MediaL.text("save")).frame(maxWidth: .infinity)
                        }
                        .frame(minHeight: NativeUI.rowHeight)
                    }
                    .nativePrimaryAction()
                    if capability["browsable"]?.bool == true {
                        Button {
                            var arguments: [String: JSONValue] = ["provider": .string(provider),
                                                                  "testConnection": .bool(true)]
                            if let hostName { arguments["hostName"] = .string(hostName) }
                            app.open("ImageHostGallery", arguments)
                        } label: {
                            HStack(spacing: NativeUI.Gap.compact) {
                                Image(systemName: "bolt.horizontal.circle")
                                Text(MediaL.text("testBrowse"))
                            }
                            .frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                        }
                        .buttonStyle(.bordered)
                        .disabled(!selected || store.value["isConfigured"]?.bool != true)
                    }
                    Button(role: .destructive) { showDisconnect = true } label: {
                        Text(MediaL.text("disconnect")).frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight)
                    }
                    .buttonStyle(.plain).foregroundStyle(.red)
                } footer: {
                    if provider != "CUSTOM" && capability["browsable"]?.bool != true { Text(MediaL.text("uploadOnly")) }
                }.disabled(action.busy)
            }
            MediaFeedback(action: action)
        }
        .autocorrectionDisabled()
        .task(id: "\(app.generation)-\(retry)") {
            draft = nil
            await store.load(app, "imageHost.get", ["provider": .string(provider)])
            if store.value != .null { draft = MediaHostDraft(provider: provider, snapshot: store.value) }
        }
        .onDisappear { action.cancel(); draft = nil }
        .confirmationDialog(MediaL.text("clearSecrets"), isPresented: $clearConfirmation, titleVisibility: .visible) {
            Button(MediaL.text("clearAndSave"), role: .destructive) { save() }
        }
        .confirmationDialog(MediaL.text("disconnectConfirm"), isPresented: $showDisconnect, titleVisibility: .visible) {
            Button(MediaL.text("disconnect"), role: .destructive) {
                action.run(app) {
                    _ = try await app.request("imageHost.disconnect", ["provider": .string(provider)])
                    await reload()
                }
            }
        }
    }

    private func configurationField(_ title: String, _ key: WritableKeyPath<MediaHostDraft, String>) -> some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
            Text(MediaL.text(title)).font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(MediaL.text(title), text: field(key), prompt: Text(""))
        }
        .padding(.vertical, 3)
    }

    private func field(_ key: WritableKeyPath<MediaHostDraft, String>) -> Binding<String> {
        Binding(get: { draft?[keyPath: key] ?? "" }, set: { draft?[keyPath: key] = $0 })
    }
    private func secret(_ key: WritableKeyPath<MediaHostDraft, MediaSecretEdit>) -> Binding<MediaSecretEdit> {
        Binding(get: { draft?[keyPath: key] ?? .preserve }, set: { draft?[keyPath: key] = $0 })
    }
    private func save() {
        guard let draft else { return }
        action.run(app) {
            _ = try await app.request("imageHost.save", try draft.arguments())
            await reload()
            if store.failure == nil { action.notice = MediaL.text("saved") }
        }
    }
    private func reload() async {
        await store.load(app, "imageHost.get", ["provider": .string(provider)])
        if store.value != .null { draft = MediaHostDraft(provider: provider, snapshot: store.value) }
    }
}

private struct MediaFormSecretRow: Identifiable, Equatable {
    let id = UUID()
    var name = ""
    var value = ""
}

private struct MediaSecretField: View {
    let title: String
    let saved: Bool
    @Binding var edit: MediaSecretEdit
    @State private var fields: [MediaFormSecretRow] = [.init()]
    private var mode: Binding<String> {
        Binding(get: { switch edit { case .preserve: return "preserve"; case .clear: return "clear"; case .replace: return "replace" } },
                set: { switch $0 { case "clear": edit = .clear; case "replace": edit = .replace(""); default: edit = .preserve } })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
            Text(MediaL.text(title))
            Picker(MediaL.text(title), selection: mode) {
                Text(MediaL.text(saved ? "preserveSaved" : "unchanged")).tag("preserve")
                Text(MediaL.text("replace")).tag("replace")
                Text(MediaL.text("clear")).tag("clear")
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: NativeUI.rowHeight)
        }
        .onChange(of: edit) { value in
            if value == .preserve || value == .clear { fields = [.init()] }
        }
        if case .replace(let value) = edit {
            if title == "formFields" {
                ForEach($fields) { $field in
                    HStack {
                        TextField(MediaL.text("fieldName"), text: $field.name)
                        SecureField(MediaL.text("fieldValue"), text: $field.value).privacySensitive()
                        Button(role: .destructive) { fields.removeAll { $0.id == field.id } } label: { Image(systemName: "minus.circle") }
                            .accessibilityLabel(MediaL.text("remove"))
                    }.autocorrectionDisabled()
                }
                Button(MediaL.text("addField")) { fields.append(.init()) }
                    .onChange(of: fields) { rows in
                        edit = .replace(rows.filter { !$0.name.isEmpty }.map { "\($0.name)=\($0.value)" }.joined(separator: "\n"))
                    }
            } else {
                SecureField(MediaL.text(title), text: Binding(get: { value }, set: { edit = .replace($0) }))
                    .privacySensitive().autocorrectionDisabled()
            }
        }
    }
}

/// Routed image-host gallery: ordinary navigation owns the page and its back
/// affordance. The picker sheet in sticker entry remains a modal selection task.
struct NativeImageHostGalleryScreen: View {
    let provider: String
    var testsConnection = false
    var hostName: String? = nil

    var body: some View {
        MediaHostGallery(provider: provider, testsConnection: testsConnection, hostName: hostName)
    }
}

struct MediaHostGallery: View {
    let provider: String
    var testsConnection = false
    var hostName: String? = nil
    /// The modal picker owns a local NavigationStack because app routes cannot
    /// present above a SwiftUI sheet. Routed galleries use the app viewer route.
    var onPresent: ((MediaImagePresentation) -> Void)? = nil
    var onChoose: (([MediaHostedImage]) -> Void)?
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var action = MediaAction()
    @State private var service: MediaHostService?
    @State private var images: [MediaHostedImage] = []
    @State private var selection: Set<String> = []
    @State private var gifOnly = false
    @State private var pendingDeletion: DeletionPrompt?
    @State private var confirmDelete = false
    @State private var connectionNotice: UUID?
    @State private var didLoad = false
    @State private var listing = false
    @Environment(\.dynamicTypeSize) private var typeSize
    private var visibleImages: [MediaHostedImage] { images.filter { !gifOnly || $0.isGIF } }
    private struct DeletionPrompt {
        let name: String
        let ticket: MediaHostService.Confirmation
        let service: MediaHostService
        let generation: Int
    }

    var body: some View {
        Group {
            if onChoose == nil { managementList }
            else { selectionGrid }
        }
        .navigationTitle(MediaL.text("uploaded"))
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if onChoose != nil { Button(MediaL.text("close")) { dismiss() } }
            }
            ToolbarItem(placement: .primaryAction) {
                if let onChoose {
                    Button(MediaL.text("addSelected")) {
                        onChoose(images.filter { selection.contains($0.id) })
                        dismiss()
                    }.disabled(selection.isEmpty || action.busy)
                } else {
                    Button(MediaL.text("refresh")) { load() }.disabled(action.busy)
                }
            }
        }
        .task(id: connectionNotice) {
            guard let token = connectionNotice else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            if connectionNotice == token { connectionNotice = nil }
        }
        .task(id: app.generation) {
            action.cancel()
            images = []
            selection = []
            didLoad = false
            confirmDelete = false
            pendingDeletion = nil
            service = MediaHostService(transport: app.transport)
            load()
        }
        .onDisappear { action.cancel() }
        .alert(pendingDeletion.map { MediaL.format("galleryDeleteTitle", $0.name) } ?? MediaL.text("delete"),
               isPresented: $confirmDelete, presenting: pendingDeletion) { prompt in
            Button(MediaL.text("cancel"), role: .cancel) {}
            Button(MediaL.text("galleryDeleteAction"), role: .destructive) { delete(prompt) }
        } message: { _ in
            Text(MediaL.text("galleryDeleteWarning"))
        }
    }

    private var managementList: some View {
        List {
            if connectionNotice != nil || action.busy || action.failure != nil || action.notice != nil {
                Section { galleryStatus }
            }
            if didLoad {
                Section {
                    if visibleImages.isEmpty {
                        Text(MediaL.text(images.isEmpty ? "noImages" : "noMatchingImages")).foregroundStyle(.secondary)
                    }
                    ForEach(visibleImages) { image in managementRow(image) }
                } header: {
                    HStack {
                        let visible = visibleImages.count
                        Text(visible == images.count
                            ? MediaL.format("galleryHeading", images.count)
                            : MediaL.format("galleryFilteredHeading", visible, images.count))
                        Spacer(minLength: 8)
                        Text(MediaL.text(provider))
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: NativeUI.Gap.compact) {
                        if let hostName { Text(verbatim: hostName).fontWeight(.semibold) }
                        Text(MediaL.text("galleryHelp"))
                    }
                }
                .disabled(action.busy)
                Section { Toggle(MediaL.text("gifOnly"), isOn: $gifOnly) }
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #endif
    }

    @ViewBuilder private var galleryStatus: some View {
        if action.busy {
            ProgressView(MediaL.text(listing && testsConnection ? "testingConnection" : listing ? "uploaded" : "galleryDeleting"))
        } else if let failure = action.failure {
            if !listing && failure.code == "IMAGE_DELETE_UNVERIFIED" {
                VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
                    Label(MediaL.text("galleryDeleteUnverified"), systemImage: "exclamationmark.triangle")
                    Button(MediaL.text("refresh"), action: load)
                }
            } else {
                NativeFailureView(failure: failure, retry: load)
            }
        } else if connectionNotice != nil {
            Label(MediaL.text("galleryConnected"), systemImage: "checkmark.circle")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        if let notice = action.notice {
            Label(notice, systemImage: "checkmark.circle.fill").font(.subheadline)
        }
    }

    private func managementRow(_ image: MediaHostedImage) -> some View {
        HStack(spacing: NativeUI.Gap.item) {
            Button { open(image) } label: {
                HStack(spacing: NativeUI.Gap.group) {
                    NativeUI.secondary.opacity(0.08)
                        .overlay { NativeRemoteImage(url: image.url, aspectFit: true).allowsHitTesting(false).accessibilityHidden(true) }
                        .frame(width: 50, height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: NativeUI.Radius.thumbnail))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: image.name).font(.body.weight(.medium))
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        let details = [image.mimeType, image.sizeBytes.map {
                            ByteCountFormatter.string(fromByteCount: $0, countStyle: .file)
                        }].compactMap { $0 }.joined(separator: " · ")
                        if !details.isEmpty { Text(verbatim: details).font(.caption).foregroundStyle(.secondary) }
                        if let uploadTime = image.uploadTime { Text(verbatim: uploadTime).font(.caption).foregroundStyle(.secondary) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                Button(MediaL.text("view")) { open(image) }
                ShareLink(item: image.url) { Text(MediaL.text("copyShare")) }
                Button(MediaL.text("delete"), role: .destructive) { prepareDeletion(image) }
                    .disabled(action.failure != nil)
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3).frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(MediaL.format("galleryImageActions", image.name))
        }
        .padding(.vertical, 4)
    }

    private var selectionGrid: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: NativeUI.Gap.section) {
                galleryStatus
                Toggle(MediaL.text("gifOnly"), isOn: $gifOnly)
                Text(MediaL.text("selectionCount") + ": \(selection.count)").font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 160 : 100), spacing: NativeUI.Gap.group)], spacing: NativeUI.Gap.section) {
                    ForEach(visibleImages) { image in
                        VStack(spacing: NativeUI.Gap.compact) {
                            Button { open(image) } label: {
                                NativeUI.secondary.opacity(0.08).aspectRatio(1, contentMode: .fit)
                                    .overlay { NativeRemoteImage(url: image.url, aspectFit: true).padding(4).allowsHitTesting(false) }
                                    .clipShape(RoundedRectangle(cornerRadius: NativeUI.Radius.tile))
                            }.buttonStyle(.plain).accessibilityLabel(MediaL.text("view") + ": " + image.name)
                            Text(image.name).font(.caption).lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                            Button { if !selection.insert(image.id).inserted { selection.remove(image.id) } } label: {
                                Label(MediaL.text("select"), systemImage: selection.contains(image.id) ? "checkmark.circle.fill" : "circle")
                                    .frame(minHeight: 44)
                            }.accessibilityLabel(MediaL.text("select") + ": " + image.name)
                                .accessibilityAddTraits(selection.contains(image.id) ? .isSelected : [])
                        }
                    }
                }.disabled(action.busy)
                if didLoad && visibleImages.isEmpty && !action.busy && action.failure == nil { Text(MediaL.text(images.isEmpty ? "noImages" : "noMatchingImages")) }
            }.padding()
        }
    }

    private func prepareDeletion(_ image: MediaHostedImage) {
        guard let service, !action.busy, action.failure == nil else { return }
        do {
            let ticket = try service.confirmation(for: image.id)
            pendingDeletion = DeletionPrompt(name: image.name, ticket: ticket, service: service, generation: app.generation)
            confirmDelete = true
        } catch { action.failure = error as? NativeFailure }
    }

    private func delete(_ prompt: DeletionPrompt) {
        guard service === prompt.service, prompt.generation == app.generation, !action.busy else { return }
        connectionNotice = nil
        listing = false
        action.run(app) {
            try await prompt.service.deleteConfirmed(prompt.ticket)
            try Task.checkCancellation()
            guard prompt.generation == app.generation, service === prompt.service else { return }
            images = prompt.service.images
            action.notice = MediaL.format("galleryDeleted", prompt.name)
        }
    }

    private func open(_ image: MediaHostedImage) {
        let visible = visibleImages
        guard let index = visible.firstIndex(where: { $0.id == image.id }) else { return }
        let presentation = MediaImagePresentation(urls: visible.map(\.url), index: index)
        if let onPresent {
            onPresent(presentation)
        } else {
            app.open("ImageViewer", ["urls": .array(presentation.urls.map(JSONValue.string)),
                                     "index": .integer(Int64(presentation.index))])
        }
    }
    private func load() {
        guard let service, !action.busy else { return }
        connectionNotice = nil
        listing = true
        action.run(app) {
            let result = try await service.list(provider: provider)
            try Task.checkCancellation()
            images = result
            didLoad = true
            if testsConnection { connectionNotice = UUID() }
        }
    }
}
