import Foundation

public struct UsageWindow: Decodable, Equatable, Sendable {
    public let utilization: Double?
    public let resetsAt: Date?

    enum CodingKeys: String, CodingKey {
        case utilization
        case utilizationPrecise = "utilization_precise"
        case resetsAt = "resets_at"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Prefer the unrounded value when the endpoint sends it.
        utilization = try c.decodeIfPresent(Double.self, forKey: .utilizationPrecise)
            ?? c.decodeIfPresent(Double.self, forKey: .utilization)
        resetsAt = try c.decodeIfPresent(Date.self, forKey: .resetsAt)
    }

    public init(utilization: Double?, resetsAt: Date?) {
        self.utilization = utilization
        self.resetsAt = resetsAt
    }

    /// What is left of the whole window, in whole percent. Used is rounded first, so the
    /// two numbers shown add up to 100.
    public var left: Int? {
        utilization.map { max(0, 100 - Int($0.rounded())) }
    }
}

/// A weekly limit that counts one model only, such as Fable.
public struct ScopedLimit: Equatable, Sendable {
    /// The model's name as the endpoint gives it, e.g. "Fable".
    public let name: String
    public let window: UsageWindow

    public init(name: String, window: UsageWindow) {
        self.name = name
        self.window = window
    }
}

/// The parts of `GET /api/oauth/usage` this app reads. Everything else is ignored.
public struct UsageResponse: Decodable, Equatable, Sendable {
    public let fiveHour: UsageWindow?
    public let sevenDay: UsageWindow?
    /// The weekly limits of single models, in the endpoint's order. Empty when there are none.
    public let scopedWeekly: [ScopedLimit]

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
        case limits
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fiveHour = try c.decodeIfPresent(UsageWindow.self, forKey: .fiveHour)
        sevenDay = try c.decodeIfPresent(UsageWindow.self, forKey: .sevenDay)
        // An entry this app can't read is skipped: it must not take the main numbers down with it.
        let entries = (try? c.decodeIfPresent([LimitEntry].self, forKey: .limits)) ?? []
        scopedWeekly = entries.compactMap(\.scopedWeekly)
    }

    public static func decode(_ data: Data) throws -> UsageResponse {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { d in
            let s = try d.singleValueContainer().decode(String.self)
            if let date = parseISODate(s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "Bad date \(s)"))
        }
        return try decoder.decode(UsageResponse.self, from: data)
    }
}

/// One entry of the response's `limits` list. Decoding never fails; an entry that is
/// not a readable one-model weekly limit has a nil `scopedWeekly`.
private struct LimitEntry: Decodable {
    let scopedWeekly: ScopedLimit?

    private struct Raw: Decodable {
        struct Scope: Decodable { let model: Model? }
        struct Model: Decodable { let display_name: String? }
        let kind: String
        let percent: Double?
        let percent_precise: Double?
        let resets_at: Date?
        let scope: Scope?
    }

    init(from decoder: Decoder) throws {
        guard let raw = try? Raw(from: decoder), raw.kind == "weekly_scoped",
              let name = raw.scope?.model?.display_name, !name.isEmpty else {
            scopedWeekly = nil
            return
        }
        scopedWeekly = ScopedLimit(name: name, window: UsageWindow(
            utilization: raw.percent_precise ?? raw.percent, resetsAt: raw.resets_at))
    }
}

public func parseISODate(_ s: String) -> Date? {
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    if let d = plain.date(from: s) { return d }
    // Fractional seconds of any length ("…:00.123456+00:00"): parse without them, add them back.
    if let dot = s.firstIndex(of: "."),
       let end = s[dot...].firstIndex(where: { !$0.isNumber && $0 != "." }) {
        let frac = Double("0" + s[dot..<end]) ?? 0
        if let d = plain.date(from: String(s[..<dot]) + String(s[end...])) { return d + frac }
    }
    return nil
}

/// "2d 4h", "1h 12m", "5m", "now".
public func formatRemaining(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds))
    let d = s / 86400, h = s % 86400 / 3600, m = s % 3600 / 60
    if d > 0 { return "\(d)d \(h)h" }
    if h > 0 { return "\(h)h \(m)m" }
    if m > 0 { return "\(m)m" }
    return "now"
}
