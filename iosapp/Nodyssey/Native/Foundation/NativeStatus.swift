import SwiftUI
import NodysseyNativeCore

extension NativeStore {
    // The first render precedes .task. An accepted empty response is still a value.
    var showsInitialPlaceholder: Bool { !hasValue && failure == nil && (value == .null || isLoading) }
}

struct NativeSkeletonBar: View {
    var width: CGFloat? = nil
    var height: CGFloat = 14
    var body: some View {
        RoundedRectangle(cornerRadius: 4).fill(Color.gray.opacity(0.18))
            .frame(width: width, height: height)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct NativeStoreStatus: View {
    enum Style { case plain, account, content }
    let style: Style
    @ObservedObject var store: NativeStore
    var initialLoading = false
    var silentRefresh = false
    var retry: (() -> Void)? = nil

    var body: some View {
        if store.isLoading || (initialLoading && !store.hasValue && store.value == .null && store.failure == nil) {
            if style == .content { NativeBusyView() } else { ProgressView() }
        } else if style != .plain && store.isRefreshing && !silentRefresh {
            ProgressView().controlSize(.small)
        }
        if let failure = store.failure { NativeFailureView(failure: failure, retry: retry) }
    }
}

// Commands never provide a retry closure. Account reconciliation stays with its owner.
@MainActor @ViewBuilder func nativeCommandStatus(busy: Bool, failure: NativeFailure?, notice: String? = nil) -> some View {
    if busy { ProgressView() }
    if let failure { NativeFailureView(failure: failure) }
    if let notice { Text(notice).font(.footnote).foregroundStyle(.secondary) }
}

@MainActor @ViewBuilder func nativeEmptyArray(_ store: NativeStore, _ title: String) -> some View {
    if store.value.array?.isEmpty == true { NativeEmptyView(title) }
}

func nativeRowLabel(_ title: Text) -> some View {
    HStack {
        title
        Spacer()
        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
    }
}

func nativeSectionTitle(_ title: String) -> Text { Text(title).font(.headline) }
