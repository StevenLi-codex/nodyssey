import Foundation

/// Prefer the repository instant. Never pass unparsed wire text to a label.
public struct MessageTime {
    public let date: Date
    public let day: Date

    public init?(milliseconds: Int64?, text: String?, calendar: Calendar = .current) {
        if let milliseconds {
            date = Date(timeIntervalSince1970: Double(milliseconds) / 1000)
        } else if let text {
            if let instant = try? Date(text, strategy: .iso8601.time(includingFractionalSeconds: true)) {
                date = instant
            } else if let instant = try? Date(text, strategy: .iso8601) {
                date = instant
            } else {
                let local = DateFormatter()
                local.locale = Locale(identifier: "en_US_POSIX")
                local.timeZone = calendar.timeZone
                local.dateFormat = text.count == 16 ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd HH:mm:ss"
                guard let instant = local.date(from: text) else { return nil }
                date = instant
            }
        } else { return nil }
        day = calendar.startOfDay(for: date)
    }
}
