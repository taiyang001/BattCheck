import Foundation

/// Parser for iOS Analytics battery telemetry.
///
/// Two real-world log formats are supported:
///
/// 1. Current format — `Analytics-YYYY-MM-DD-XXXXXX.ips.ca.synced`
///    A JSON aggregate log. Battery values live under `last_value_*` keys,
///    e.g. `"last_value_CycleCount": 342`,
///    `"last_value_NominalChargeCapacity": 3115`.
///    This is the format the community "Battery Stats" shortcut parses.
///
/// 2. Legacy format — `log-aggregated-*.ips`
///    A plist-style XML log with keys such as
///    `<key>com.apple.ioreport.BatteryCycleCount</key><integer>264</integer>`,
///    `<key>com.apple.power.battery.nominal_charge_capacity</key>`, etc.
///
/// In both cases the *last* occurrence of a key wins, because the aggregate
/// log appends newer snapshots after older ones.
enum AnalyticsParser {

    enum ParseError: LocalizedError {
        case unreadableFile
        case noBatteryData

        var errorDescription: String? {
            switch self {
            case .unreadableFile:
                return "无法读取这个文件，请确认它是 Analytics 日志文件。"
            case .noBatteryData:
                return "这个日志里没有找到电池数据。请确认「共享 iPhone 分析」已开启至少一天，并选择最新的 Analytics- 开头文件。"
            }
        }
    }

    static func parse(fileAt url: URL) throws -> BatteryRecord {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .isoLatin1) else {
            throw ParseError.unreadableFile
        }

        let fallbackDate = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate ?? Date()
        let record = parse(text: text,
                           fileName: url.lastPathComponent,
                           fallbackDate: fallbackDate)
        guard record.hasBatteryData else { throw ParseError.noBatteryData }
        return record
    }

    static func parse(text: String, fileName: String, fallbackDate: Date) -> BatteryRecord {
        var record = BatteryRecord(date: dateFromFileName(fileName) ?? fallbackDate,
                                   sourceFileName: fileName)

        record.cycleCount = sanitized(
            lastJSONValue("last_value_CycleCount", in: text)
                ?? lastPlistValue("com.apple.ioreport.BatteryCycleCount", in: text),
            range: 0...10_000)
        record.nominalCapacity = sanitized(
            lastJSONValue("last_value_NominalChargeCapacity", in: text)
                ?? lastPlistValue("com.apple.power.battery.nominal_charge_capacity", in: text),
            range: 500...30_000)
        record.maximumFCC = sanitized(
            lastJSONValue("last_value_MaximumFCC", in: text)
                ?? lastPlistValue("com.apple.power.battery.MaximumFCC", in: text),
            range: 500...30_000)
        record.designCapacity = sanitized(
            lastJSONValue("last_value_DesignCapacity", in: text)
                ?? lastJSONValue("last_value_ChemDesignCap", in: text)
                ?? lastPlistValue("com.apple.power.battery.design_capacity", in: text),
            range: 500...30_000)
        record.maximumCapacityPercent = sanitized(
            lastJSONValue("last_value_MaximumCapacityPercent", in: text),
            range: 1...120)
        record.maximumQmax = sanitized(
            lastJSONValue("last_value_MaximumQmax", in: text),
            range: 500...30_000)
        record.maximumTemperatureTenths = sanitized(
            lastJSONValue("last_value_MaximumTemperature", in: text),
            range: -200...800)
        record.minimumTemperatureTenths = sanitized(
            lastJSONValue("last_value_MinimumTemperature", in: text),
            range: -200...800)
        record.averageTemperatureTenths = sanitized(
            lastJSONValue("last_value_AverageTemperature", in: text),
            range: -200...800)
        record.flashWriteCount = sanitized(
            lastJSONValue("last_value_FlashWriteCount", in: text),
            range: 0...1_000_000)

        return record
    }

    // MARK: - Extraction helpers

    /// Last `"key": 123` occurrence in a JSON-ish log.
    private static func lastJSONValue(_ key: String, in text: String) -> Int? {
        let pattern = "\"\(NSRegularExpression.escapedPattern(for: key))\"\\s*:\\s*(-?\\d+)"
        return lastCapture(pattern: pattern, in: text)
    }

    /// Last `<key>name</key><integer>123</integer>` occurrence in a plist log.
    private static func lastPlistValue(_ key: String, in text: String) -> Int? {
        let pattern = "<key>\(NSRegularExpression.escapedPattern(for: key))</key>\\s*<integer>(-?\\d+)</integer>"
        return lastCapture(pattern: pattern, in: text)
    }

    private static func lastCapture(pattern: String, in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.matches(in: text, range: range).last,
              match.numberOfRanges > 1,
              let captureRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[captureRange])
    }

    private static func sanitized(_ value: Int?, range: ClosedRange<Int>) -> Int? {
        guard let value, range.contains(value) else { return nil }
        return value
    }

    /// `Analytics-2026-12-14-000000.ips.ca.synced` → 2026-12-14
    private static func dateFromFileName(_ fileName: String) -> Date? {
        let pattern = "(\\d{4})-(\\d{2})-(\\d{2})"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: fileName,
                                           range: NSRange(fileName.startIndex..., in: fileName)),
              match.numberOfRanges == 4 else {
            return nil
        }
        func component(_ index: Int) -> Int? {
            guard let range = Range(match.range(at: index), in: fileName) else { return nil }
            return Int(fileName[range])
        }
        guard let year = component(1), let month = component(2), let day = component(3) else {
            return nil
        }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        return Calendar.current.date(from: components)
    }
}
