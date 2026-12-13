import Foundation

/// Local JSON-backed store for imported battery records.
/// Kept deliberately simple (no SwiftData) so the app runs on iOS 16.
@MainActor
final class RecordStore: ObservableObject {
    @Published private(set) var records: [BatteryRecord] = []

    private let fileURL: URL

    init() {
        let documents = FileManager.default.urls(for: .documentDirectory,
                                                 in: .userDomainMask)[0]
        fileURL = documents.appendingPathComponent("battcheck-records.json")
        load()
    }

    var latest: BatteryRecord? { records.last }

    func add(_ record: BatteryRecord) {
        records.removeAll { $0.dedupeKey == record.dedupeKey }
        records.append(record)
        records.sort { $0.date < $1.date }
        save()
    }

    func remove(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
        save()
    }

    func removeAll() {
        records = []
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([BatteryRecord].self, from: data) {
            records = decoded.sorted { $0.date < $1.date }
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(records) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

// MARK: - Trend estimation

extension RecordStore {
    /// Linear-regression estimate of when health reaches 80%.
    /// Returns nil when there is not enough history (needs ≥2 records
    /// spanning ≥7 days with a negative slope). This is an estimate only.
    var estimatedDateAt80Percent: Date? {
        let points: [(days: Double, health: Double)] = records.compactMap { record in
            guard let health = record.healthPercent else { return nil }
            return (record.date.timeIntervalSince1970 / 86_400, health)
        }
        guard points.count >= 2,
              let first = points.first, let last = points.last,
              last.days - first.days >= 7 else {
            return nil
        }
        let n = Double(points.count)
        let meanX = points.reduce(0) { $0 + $1.days } / n
        let meanY = points.reduce(0) { $0 + $1.health } / n
        let numerator = points.reduce(0) { $0 + ($1.days - meanX) * ($1.health - meanY) }
        let denominator = points.reduce(0) { $0 + ($1.days - meanX) * ($1.days - meanX) }
        guard denominator > 0 else { return nil }
        let slope = numerator / denominator // health points per day
        guard slope < -0.0001 else { return nil }
        let intercept = meanY - slope * meanX
        let daysAt80 = (80 - intercept) / slope
        guard daysAt80 > last.days else { return nil }
        return Date(timeIntervalSince1970: daysAt80 * 86_400)
    }

    /// Average cycles per 30 days across the recorded history.
    var cyclesPerMonth: Double? {
        let points = records.compactMap { record -> (Date, Int)? in
            guard let cycles = record.cycleCount else { return nil }
            return (record.date, cycles)
        }
        guard let first = points.first, let last = points.last, points.count >= 2 else {
            return nil
        }
        let days = last.0.timeIntervalSince(first.0) / 86_400
        guard days >= 7 else { return nil }
        return Double(last.1 - first.1) / days * 30
    }
}
