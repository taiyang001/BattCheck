import SwiftUI
import Charts

/// History charts: health, nominal capacity and cycle count over time,
/// plus a linear estimate of when health reaches 80%.
struct TrendView: View {
    @ObservedObject var store: RecordStore

    var body: some View {
        List {
            if store.records.count < 2 {
                Section {
                    Text("导入至少两天的日志后，这里会画出健康度、容量和循环次数的变化曲线，并估算健康度降到 80% 的日期。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }

            let healthPoints = store.records.compactMap { record -> (Date, Double)? in
                guard let health = record.healthPercent else { return nil }
                return (record.date, health)
            }
            if healthPoints.count >= 2 {
                Section("健康度趋势（%）") {
                    Chart(healthPoints, id: \.0) { point in
                        LineMark(x: .value("日期", point.0),
                                 y: .value("健康度", point.1))
                            .foregroundStyle(.green)
                        PointMark(x: .value("日期", point.0),
                                  y: .value("健康度", point.1))
                            .foregroundStyle(.green)
                        RuleMark(y: .value("更换线", 80))
                            .foregroundStyle(.red.opacity(0.6))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                    .frame(height: 200)
                }
            }

            let capacityPoints = store.records.compactMap { record -> (Date, Int)? in
                guard let capacity = record.nominalCapacity else { return nil }
                return (record.date, capacity)
            }
            if capacityPoints.count >= 2 {
                Section("实际容量趋势（mAh）") {
                    Chart(capacityPoints, id: \.0) { point in
                        LineMark(x: .value("日期", point.0),
                                 y: .value("容量", point.1))
                            .foregroundStyle(.blue)
                        PointMark(x: .value("日期", point.0),
                                  y: .value("容量", point.1))
                            .foregroundStyle(.blue)
                    }
                    .frame(height: 200)
                }
            }

            let cyclePoints = store.records.compactMap { record -> (Date, Int)? in
                guard let cycles = record.cycleCount else { return nil }
                return (record.date, cycles)
            }
            if cyclePoints.count >= 2 {
                Section("循环次数趋势") {
                    Chart(cyclePoints, id: \.0) { point in
                        LineMark(x: .value("日期", point.0),
                                 y: .value("循环", point.1))
                            .foregroundStyle(.orange)
                        PointMark(x: .value("日期", point.0),
                                  y: .value("循环", point.1))
                            .foregroundStyle(.orange)
                    }
                    .frame(height: 200)
                }
            }

            Section("估算") {
                if let date = store.estimatedDateAt80Percent {
                    HStack {
                        Text("健康度降到 80% 约在")
                        Spacer()
                        Text(date, style: .date).fontWeight(.semibold)
                    }
                    Text("按已记录的衰减速度线性外推，仅供参考，实际衰减会受温度和使用习惯影响。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("记录跨度满 7 天且健康度有下降趋势后，这里会给出 80% 估算日期。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                if let perMonth = store.cyclesPerMonth {
                    HStack {
                        Text("平均每月循环")
                        Spacer()
                        Text(String(format: "%.1f 次", perMonth)).fontWeight(.semibold)
                    }
                }
            }

            Section("全部记录") {
                ForEach(store.records.reversed()) { record in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(record.date, style: .date)
                                .font(.subheadline)
                            Text(record.sourceFileName)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if let health = record.healthPercent {
                            Text(String(format: "%.1f%%", health))
                                .fontWeight(.semibold)
                        }
                        if let cycles = record.cycleCount {
                            Text("\(cycles) 次")
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    // records are shown reversed; map offsets back
                    let reversed = Array(store.records.reversed())
                    let ids = offsets.map { reversed[$0].id }
                    let originalOffsets = IndexSet(
                        store.records.indices.filter { ids.contains(store.records[$0].id) })
                    store.remove(at: originalOffsets)
                }
            }
        }
        .navigationTitle("趋势")
    }
}
