import Foundation

/// One battery snapshot parsed from a single iOS Analytics log file.
/// Every field is optional: a field that is not present in the log stays
/// `nil` and is simply not shown in the UI. No placeholder data, ever.
struct BatteryRecord: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    /// Date of the log (parsed from the file name when possible).
    var date: Date
    var sourceFileName: String

    /// last_value_CycleCount / com.apple.ioreport.BatteryCycleCount
    var cycleCount: Int?
    /// last_value_NominalChargeCapacity / com.apple.power.battery.nominal_charge_capacity (mAh)
    var nominalCapacity: Int?
    /// last_value_MaximumFCC / com.apple.power.battery.MaximumFCC (mAh)
    var maximumFCC: Int?
    /// last_value_DesignCapacity / com.apple.power.battery.design_capacity (mAh)
    var designCapacity: Int?
    /// last_value_MaximumCapacityPercent (raw, unsmoothed)
    var maximumCapacityPercent: Int?
    /// last_value_MaximumQmax (mAh)
    var maximumQmax: Int?
    /// last_value_MaximumTemperature, in tenths of a degree Celsius
    var maximumTemperatureTenths: Int?
    /// last_value_MinimumTemperature, in tenths of a degree Celsius
    var minimumTemperatureTenths: Int?
    /// last_value_AverageTemperature, in tenths of a degree Celsius
    var averageTemperatureTenths: Int?
    /// last_value_FlashWriteCount
    var flashWriteCount: Int?

    /// Real health = current nominal capacity / design capacity.
    /// Falls back to the raw percentage from the log when capacities are missing.
    var healthPercent: Double? {
        if let nominal = nominalCapacity, let design = designCapacity, design > 0 {
            return Double(nominal) / Double(design) * 100
        }
        if let percent = maximumCapacityPercent {
            return Double(percent)
        }
        return nil
    }

    /// Capacity relative to this specific cell's original full charge capacity.
    var relativeToFCCPercent: Double? {
        guard let nominal = nominalCapacity, let fcc = maximumFCC, fcc > 0 else { return nil }
        return Double(nominal) / Double(fcc) * 100
    }

    /// Gap between chemical max (Qmax) and usable nominal capacity.
    /// A large gap hints at elevated internal resistance.
    var qmaxGapPercent: Double? {
        guard let qmax = maximumQmax, let nominal = nominalCapacity, qmax > 0 else { return nil }
        return Double(qmax - nominal) / Double(qmax) * 100
    }

    var maximumTemperature: Double? { maximumTemperatureTenths.map { Double($0) / 10 } }
    var minimumTemperature: Double? { minimumTemperatureTenths.map { Double($0) / 10 } }
    var averageTemperature: Double? { averageTemperatureTenths.map { Double($0) / 10 } }

    /// True when at least one meaningful battery field was found.
    var hasBatteryData: Bool {
        cycleCount != nil || nominalCapacity != nil || maximumFCC != nil
            || maximumCapacityPercent != nil
    }

    /// Identity used for de-duplication when importing the same log twice.
    var dedupeKey: String {
        let day = Calendar.current.startOfDay(for: date).timeIntervalSince1970
        return "\(Int(day))-\(cycleCount ?? -1)-\(nominalCapacity ?? -1)"
    }
}
