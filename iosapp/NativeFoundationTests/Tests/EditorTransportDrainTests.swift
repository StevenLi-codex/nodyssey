import Foundation
import Testing
import NodysseyNativeCore
@testable import NativeFoundation

@Suite @MainActor struct EditorTransportDrainTests {
    @Test func cancellingUploadThroughAppTransportRetainsFileUntilReaderTerminates() async throws {
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        let bytes = Data("synthetic attachment".utf8)
        try bytes.write(to: source)
        defer { try? FileManager.default.removeItem(at: source) }

        let reader = UploadReader()
        let transport = CallbackNativeTransport(drainingRequest: { operation, _, reply, terminate in
            #expect(operation == "editor.image.upload")
            reader.reply = reply
            reader.terminate = terminate
            return NativeCancellation { Task { @MainActor in reader.cancelled = true } }
        }, observe: { _, _, _ in NativeCancellation {} })
        let app = NativeAppModel(transport: transport)
        let editor = EditorViewModel(mode: .message(uid: 811), transport: app.transport, arguments: [:])
        editor.addFile(source)
        editor.upload(try #require(editor.attachments.first?.id))
        try await eventually { reader.reply != nil }

        editor.invalidate()
        try await editor.close()
        try await eventually { reader.cancelled }
        #expect(try Data(contentsOf: source) == bytes)
        reader.reply?(#"{"ok":true,"data":null}"#)
        #expect(FileManager.default.fileExists(atPath: source.path))
        let terminate = try #require(reader.terminate)
        terminate()
        #expect(!FileManager.default.fileExists(atPath: source.path))
    }

    @MainActor private final class UploadReader {
        var reply: (@Sendable (String) -> Void)?
        var terminate: (@Sendable () -> Void)?
        var cancelled = false
    }
}
