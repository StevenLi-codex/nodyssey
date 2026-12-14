import SwiftUI
import NodysseyNativeCore

func CT(_ key: String) -> String { NSLocalizedString("content." + key, tableName: "Content", bundle: .main, comment: "") }

struct ContentThreadJumpSheet: View {
    let page: Int64
    let total: Int64
    let loadedCount: Int
    let resume: ContentReadingTarget?
    let go: (ContentReadingTarget, Bool) -> Void
    @State private var entry = ContentJumpEntry()
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NativeUI.Gap.section) {
                HStack(spacing: NativeUI.Gap.group) {
                    if let resume, resume.page != page {
                        Button { go(resume, false) } label: {
                            Label { VStack(alignment: .leading) { Text(CT("resume")); Text("\(resume.page)" + (resume.floor.map { " · " + $0 } ?? "")).font(.caption) } } icon: { Image(systemName: "bookmark") }
                                .frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight, alignment: .leading)
                        }
                    }
                    Button { go(.init(floor: nil, page: total), true) } label: {
                        Label { VStack(alignment: .leading) { Text(CT("latest")); Text("\(total)").font(.caption) } } icon: { Image(systemName: "arrow.down.to.line") }
                            .frame(maxWidth: .infinity, minHeight: NativeUI.rowHeight, alignment: .leading)
                    }
                }.buttonStyle(.bordered)
                if total > 1 {
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: NativeUI.Gap.item) {
                                ForEach(1...max(1, total), id: \.self) { number in
                                    Button { go(.init(floor: nil, page: number), false) } label: {
                                        Text("\(number)").monospacedDigit().frame(minWidth: NativeUI.rowHeight, minHeight: NativeUI.rowHeight)
                                            .background(number == page ? NativeUI.accent.opacity(NativeUI.tintFill) : Color.clear, in: RoundedRectangle(cornerRadius: NativeUI.Radius.tile))
                                    }.id(number)
                                }
                            }
                        }.onAppear { proxy.scrollTo(page, anchor: .center) }
                    }
                }
                HStack {
                    TextField(entry.floor ? "#" : "\(page)", text: Binding(get: { entry.text }, set: { entry.update($0) }))
                        .textFieldStyle(.roundedBorder).onSubmit(submit)
                        #if os(iOS)
                        .keyboardType(.numberPad).submitLabel(.go)
                        #endif
                        .accessibilityLabel(CT(entry.floor ? "floor" : "page"))
                    Text("/ \(total)").font(.caption).foregroundStyle(.secondary)
                    Button { entry.toggleUnit() } label: {
                        Label(CT(entry.floor ? "floor" : "page"), systemImage: "arrow.up.arrow.down").frame(minHeight: 44)
                    }
                    Button(action: submit) { Image(systemName: "arrow.right").frame(minWidth: 44, minHeight: 44) }
                        .disabled(entry.target(total: total) == nil).accessibilityLabel(CT("go"))
                }
                Text(String(format: CT("loadedFloors"), loadedCount)).font(.caption).foregroundStyle(.secondary)
            }.padding(NativeUI.Gap.section)
        }.accessibilityLabel(CT("page"))
            .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }
    private func submit() { if let target = entry.target(total: total) { go(target, false) } }
}

struct ContentThreadFrames: PreferenceKey {
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) { value.merge(nextValue(), uniquingKeysWith: { _, new in new }) }
}
struct ContentThreadFrame: ViewModifier {
    let id: String
    func body(content: Content) -> some View {
        content.background(GeometryReader { geometry in
            Color.clear.preference(key: ContentThreadFrames.self, value: [id: geometry.frame(in: .named("thread.viewport"))])
        })
    }
}
