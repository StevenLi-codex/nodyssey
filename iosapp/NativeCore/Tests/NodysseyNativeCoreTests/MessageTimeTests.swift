import Foundation
import Testing
@testable import NodysseyNativeCore

struct MessageTimeTests {
    @Test func localMidnightAndFallback() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 8 * 3600))
        let before = try #require(MessageTime(milliseconds: nil, text: "2026-12-14T15:59:59Z", calendar: calendar))
        let after = try #require(MessageTime(milliseconds: nil, text: "2026-12-14T16:05:00.234Z", calendar: calendar))
        #expect(before.day != after.day)
        #expect(after.day == MessageTime(milliseconds: nil, text: "2026-12-15T00:05:00+08:00", calendar: calendar)?.day)
        #expect(after.day == MessageTime(milliseconds: nil, text: "2026-12-15 00:05:00", calendar: calendar)?.day)
        #expect(calendar.component(.hour, from: after.date) == 0)
        #expect(MessageTime(milliseconds: 0, text: "invalid")?.date == Date(timeIntervalSince1970: 0))
        #expect(MessageTime(milliseconds: nil, text: "invalid") == nil)
        #expect(MessageTime(milliseconds: nil, text: nil) == nil)
    }
}
