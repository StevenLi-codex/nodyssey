import SwiftUI
import NodysseyNativeCore

/// Shared horizontal inset for every My-page group, including the attendance row.
struct AccountProfileGroupRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, NativeUI.Gap.group).padding(.vertical, NativeUI.Gap.row)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(NativeGlassSurface(role: .profile))
    }
}

/// The Android profile is a directory, not a long settings menu. Keep its
/// content/community grouping, with native symbols and no per-entry card chrome.
struct AccountProfileDirectory: View {
    @EnvironmentObject private var app: NativeAppModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let entries: [Entry]

    struct Entry: Identifiable {
        let title: String
        let symbol: String
        let route: String
        let arguments: [String: JSONValue]
        var id: String { title }
        init(_ title: String, _ symbol: String, _ route: String, _ arguments: [String: JSONValue] = [:]) {
            self.title = title; self.symbol = symbol; self.route = route; self.arguments = arguments
        }
    }

    var body: some View {
        // Original ProfileScreen uses four tracks, including a short final row.
        // Only accessibility categories change the column count, not phone width.
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: NativeUI.Gap.tight), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4), spacing: NativeUI.Gap.tight) {
            ForEach(entries) { entry in
                Button { app.open(entry.route, entry.arguments) } label: {
                    VStack(spacing: 7) {
                        Image(systemName: entry.symbol).font(.body).foregroundStyle(.tint).accessibilityHidden(true)
                        Text(LocalizedStringKey(entry.title)).font(.caption.weight(.medium)).foregroundStyle(.primary)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityIdentifier(entry.title)
            }
        }.padding(.vertical, 4)
    }
}

/// Compact My-page identity, deliberately separate from the full space header.
/// Bio, full registration date and repeated rank belong to the space, not here.
struct AccountProfileIdentity: View {
    @Environment(\.locale) private var locale
    let profile: JSONValue
    var body: some View {
        HStack(spacing: NativeUI.Gap.row) {
            ZStack {
                Circle().fill(.secondary.opacity(0.10))
                if let url = profile.nativeString("avatarUrl"), !url.isEmpty { NativeRemoteImage(url: url) }
                else { Image(systemName: "person.fill").foregroundStyle(.secondary) }
            }.frame(width: 44, height: 44).clipShape(Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: NativeUI.Gap.micro) {
                Text(profile.nativeString("name") ?? "").font(.headline).lineLimit(1)
                if let uid = profile.nativeInt("uid") {
                    if let raw = profile.nativeString("createdAt"), let month = AccountProfileDate.registrationMonth(raw) {
                        // String arguments preserve the full Kotlin Long domain; %d would truncate UID.
                        Text(String(format: String(localized: "native.account.member_since", table: "Account"), locale: locale,
                                    String(month.year), String(month.month), String(uid)))
                            .font(.caption2).foregroundStyle(.secondary)
                    } else { Text("UID \(String(uid))").font(.caption2).foregroundStyle(.secondary) }
                }
            }
            Spacer(minLength: 0)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct AccountProfileWelcome: View {
    @EnvironmentObject private var app: NativeAppModel
    var body: some View {
        VStack(spacing: NativeUI.Gap.item) {
            // Fixed avatar silhouette and mask match the guest image slot.
            Image(systemName: "person.fill").font(.system(size: 40))
                .foregroundStyle(.tint).frame(width: 96, height: 96)
                .background(NativeUI.accent.opacity(NativeUI.tintFill), in: Circle())
                .accessibilityHidden(true)
            Text(verbatim: app.siteName ?? "Nodyssey")
                .font(.title3.bold()).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                .padding(.top, 8)
        }.padding(.vertical, 16).frame(maxWidth: .infinity)
    }
}

struct AccountProfileBenefit: View {
    let symbol: String
    let title: LocalizedStringKey
    var body: some View {
        HStack(spacing: NativeUI.Gap.group) {
            Image(systemName: symbol).font(.title3).foregroundStyle(.tint)
                .frame(width: 40, height: 40)
                .background(NativeUI.accent.opacity(NativeUI.tintFill), in: RoundedRectangle(cornerRadius: NativeUI.Radius.tile))
                .accessibilityHidden(true)
            Text(title).font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
        }.padding(.vertical, 4)
    }
}

struct AccountProfileAttendance: View {
    @EnvironmentObject private var app: NativeAppModel
    @StateObject private var status = NativeStore()
    @StateObject private var action = AccountAction()
    @State private var choosing = false
    @State private var showBoard = false
    @State private var boardPage: Int64 = 1
    @StateObject private var board = NativeStore()
    @State private var attendance = AccountAttendanceState()
    @State private var attendanceGeneration: Int?
    @State private var attendanceNow = Date()
    @Environment(\.scenePhase) private var scenePhase
    private var attendanceScope: AccountAttendanceState.Scope? {
        guard let uid = status.value["uid"]?.int,
              let epoch = app.session["identityEpoch"]?.string,
              let site = app.activeSite?.rawValue else { return nil }
        return .init(generation: app.generation, identityEpoch: epoch, site: site, uid: uid)
    }
    private var presentation: AccountAttendanceState.Presentation {
        guard attendanceGeneration == app.generation else { return app.isSignedIn ? .unknown : .guest }
        return attendance.presentation(status: status.value, isSignedIn: app.isSignedIn, scope: attendanceScope, now: attendanceNow)
    }
    private func openBoard() { boardPage = 1; showBoard = true }
    private var boardLabel: some View {
        HStack(spacing: NativeUI.Gap.tight) {
            Text(String(localized: "native.account.attendance_view_board", table: "Account"))
            Image(systemName: "chevron.right").accessibilityHidden(true)
        }
        .font(.caption).foregroundStyle(.tint).fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: 44).contentShape(Rectangle())
    }
    var body: some View {
        VStack(alignment: .leading, spacing: NativeUI.Gap.item) {
            if app.isSignedIn {
                NativeStoreStatus(style: .account, store: status) { Task { await status.load(app, "attendance.status") } }
                if presentation.isDone {
                    Button(action: openBoard) {
                        HStack(spacing: NativeUI.Gap.group) {
                            Group {
                                if case let .reward(gain) = presentation {
                                    Text(String(format: String(localized: "native.account.attendance_reward", table: "Account"), String(gain)))
                                } else {
                                    Text(String(localized: "native.account.attendance_amount_unavailable", table: "Account"))
                                }
                            }
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            boardLabel
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                } else {
                    HStack(spacing: NativeUI.Gap.group) {
                        VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                            if presentation == .unsigned {
                                Button("profile_attendance_title") { choosing = true }.disabled(action.blocked || status.isLoading)
                                Text("profile_attendance_modes").font(.caption).foregroundStyle(.secondary)
                            } else if status.failure != nil && !status.isLoading {
                                Text("native.account.attendance_unknown", tableName: "Account").font(.subheadline).foregroundStyle(.secondary)
                            } else {
                                Text("profile_attendance_checking").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button(action: openBoard) { boardLabel }.buttonStyle(.plain)
                    }
                }
                AccountActionStatus(action: action)
            }
        }
        .sheet(isPresented: $showBoard) {
            LibraryAttendanceBoard(board: board, boardPage: $boardPage, showBoard: $showBoard) {
                Task { await board.load(app, "attendance.board", ["page": .integer(boardPage)]) }
            }
        }
        .task(id: app.generation) {
            showBoard = false; board.invalidate()
            choosing = false
            app.registerRetainedOwner(action, invalidate: { [weak action] in action?.cancel() })
            if attendanceGeneration != app.generation {
                action.cancel(); attendance.reset(); status.invalidate(); attendanceGeneration = app.generation
            }
            if app.isSignedIn { await status.loadIfStale(app, "attendance.status") }
        }
        .confirmationDialog("profile_attendance_title", isPresented: $choosing, titleVisibility: .visible) {
            Button(String(localized: "native.account.attendance_fixed", table: "Account")) { sign("FIXED_FIVE") }
            Button(String(localized: "native.account.attendance_random", table: "Account")) { sign("RANDOM") }
            Button("action_cancel", role: .cancel) {}
        } message: { Text("profile_attendance_modes") }
        // A pushed destination is not identity revocation. Keep the existing
        // action alive, including its uncertain-write gate and read-only retry.
        .onDisappear { choosing = false }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await checkAttendanceDay() } }
        }
        .task {
            await checkAttendanceDay()
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 30_000_000_000) } catch { return }
                await checkAttendanceDay()
            }
        }
    }
    private func checkAttendanceDay() async {
        let now = Date()
        let changed = AccountAttendanceState.siteDay(now) != AccountAttendanceState.siteDay(attendanceNow)
        attendanceNow = now
        guard changed, app.isSignedIn, attendanceGeneration == app.generation else { return }
        choosing = false
        if action.canRefresh { action.refreshOnly() }
        else if !action.blocked { await status.load(app, "attendance.status") }
    }
    private func sign(_ mode: String) {
        guard app.isSignedIn, presentation == .unsigned, !action.blocked,
              let scope = attendanceScope,
              let day = status.value["date"]?.string,
              day == AccountAttendanceState.siteDay() else { return }
        let generation = app.generation
        action.perform(app, operation: "attendance.sign", arguments: ["mode": .string(mode), "confirmed": .bool(true)], read: {
            // Load through the store's owner, not its public value: cancellation
            // must not restore the pre-write internal snapshot over this readback.
            await status.load(app, "attendance.status")
            try Task.checkCancellation()
            guard generation == app.generation else { throw CancellationError() }
            if let failure = status.failure { throw failure }
            guard status.value["uid"]?.int == scope.uid,
                  let date = status.value["date"]?.string, date >= day,
                  status.value["hasSignedIn"]?.bool != nil else {
                throw NativeFailure(code: "INVALID_RESPONSE", message: "")
            }
        }, received: { attendance.receive($0, scope: scope, day: day) })
    }
}

struct AccountProfileBalances: View {
    @EnvironmentObject private var app: NativeAppModel
    let profile: JSONValue
    var body: some View {
        HStack(spacing: NativeUI.Gap.micro) { balances }
            // The joined balance strip has its own outer mask.
            .clipShape(RoundedRectangle(cornerRadius: NativeUI.Radius.block))
    }
    private var balances: some View {
        Group {
            balance("profile_chicken", key: "chickenCount", route: "Credit")
            balance("profile_stars", key: "starCount", route: "Stardust")
            balance("profile_assets_level", key: "rank", route: "Assets")
        }
    }
    private func balance(_ title: LocalizedStringKey, key: String, route: String) -> some View {
        Button { app.open(route) } label: {
            VStack(alignment: .leading, spacing: NativeUI.Gap.tight) {
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text(key == "rank"
                     ? profile.nativeInt(key).map { "Lv \($0)" } ?? String(localized: "profile_level_unknown")
                     : profile.nativeInt(key).map(String.init) ?? "—")
                    .font(.headline).monospacedDigit().foregroundStyle(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }.padding(NativeUI.Gap.row).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .background(.tint.opacity(NativeUI.tintWash))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .combine)
    }
}
