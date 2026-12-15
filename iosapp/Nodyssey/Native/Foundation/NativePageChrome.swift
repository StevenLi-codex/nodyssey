import SwiftUI

/// Shared page chrome for the profile subpages. The header uses the same
/// transparent inline navigation title as the home feed; content cards reuse
/// the home post-card surface, radius, spacing and title weight.
extension View {
    @ViewBuilder func nativeHomeChrome() -> some View {
        self.nativeClearNavigationBar()
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder func nativeHomeBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        #if os(iOS)
        self.safeAreaBar(edge: .top, spacing: 0) {
            VStack(spacing: 0) { content() }
        }
        #else
        VStack(spacing: 0) { content(); self }
        #endif
    }

    func nativeCardListStyle() -> some View {
        self
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(NativePageSurface(canvas: true))
    }

    func nativeCardListRow() -> some View {
        self
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(NativePageSurface(canvas: true))
    }
}

/// The home search bar's glass surface, shared by every subpage search field.
struct NativeSearchBar<Trailing: View>: View {
    @EnvironmentObject private var app: NativeAppModel
    @Binding var text: String
    let prompt: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: NativeUI.Gap.item) {
            HStack(spacing: NativeUI.Gap.item) {
                Image(systemName: "magnifyingglass")
                    .font(.body.weight(.medium))
                    .foregroundStyle(NativeFeedLayout.controlForeground)
                    .accessibilityHidden(true)
                TextField(prompt, text: $text)
                    .font(.body)
                    .foregroundStyle(NativeFeedLayout.controlForeground)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .frame(minHeight: 44)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(NativeUI.secondary)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("search_clear_query"))
                }
            }
            trailing()
        }
        .padding(.horizontal, NativeUI.Gap.group)
        .padding(.vertical, NativeUI.Gap.micro)
        .background { NativeGlassSurface(opaque: app.settings.nativeBool("einkMode") == true, role: .homeSearch) }
        .padding(.horizontal, NativeFeedLayout.horizontalInset)
    }
}

extension NativeSearchBar where Trailing == EmptyView {
    init(text: Binding<String>, prompt: String) {
        self.init(text: text, prompt: prompt) { EmptyView() }
    }
}

/// Compact capsule menu used inside the glass search bar or page header.
struct NativeChromeMenu<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Menu {
            content()
        } label: {
            HStack(spacing: NativeUI.Gap.tight) {
                Text(title).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }
            .font(.subheadline)
            .foregroundStyle(isEnabled ? NativeFeedLayout.controlForeground : NativeUI.secondary)
            .padding(.horizontal, 5)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

/// Icon-only filter capsule, matching the home board rail's trailing menu.
struct NativeChromeFilterMenu<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        Menu {
            content()
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.body.weight(.medium))
                .foregroundStyle(NativeFeedLayout.controlForeground)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(Text(label))
    }
}

/// Home post-card surface (reading plane, card radius, hairline and shadow).
struct NativeCardSurface: View {
    @Environment(\.colorSchemeContrast) private var contrast
    private let shape = RoundedRectangle(cornerRadius: NativeUI.Radius.card, style: .continuous)

    var body: some View {
        NativeUI.reading
            .overlay { shape.fill(.tint).opacity(0.025) }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.primary.opacity(contrast == .increased ? 0.25 : 0.08), lineWidth: NativeUI.hairline) }
            .shadow(color: .black.opacity(0.04), radius: 3, y: 1)
            .accessibilityHidden(true)
    }
}

/// A card row with the home feed's insets, spacing and surface. Place it in a
/// List row using `nativeCardListRow()` or directly in a ScrollView.
struct NativeCard<Content: View>: View {
    var horizontalPadding: CGFloat = NativeUI.Gap.group
    var verticalPadding: CGFloat = NativeUI.Gap.item
    var spacing: CGFloat = 0
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content()
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background { NativeCardSurface().allowsHitTesting(false) }
        .padding(.horizontal, NativeFeedLayout.horizontalInset)
        .padding(.vertical, NativeUI.Gap.tight)
    }
}

struct NativeSectionTitle: View {
    let text: Text

    init(_ key: LocalizedStringKey) { text = Text(key) }
    init(_ text: Text) { self.text = text }
    init(verbatim: String) { text = Text(verbatim: verbatim) }

    var body: some View {
        text
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
            .padding(.top, NativeUI.Gap.item)
    }
}

/// Preserve section boundaries and control identities while sharing profile chrome.
struct NativeCardForm<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sections: content()) { section in
                    if !section.header.isEmpty {
                        section.header
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, NativeFeedLayout.horizontalInset + NativeUI.Gap.group)
                            .padding(.top, NativeUI.Gap.item)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if !section.content.isEmpty {
                        NativeCard(spacing: NativeUI.Gap.item) {
                            section.content
                            if !section.footer.isEmpty {
                                section.footer.font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .textFieldStyle(.roundedBorder)
            .padding(.vertical, NativeUI.Gap.item)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(NativePageSurface(canvas: true))
        .nativePageCanvas()
        .nativeHomeChrome()
    }
}
