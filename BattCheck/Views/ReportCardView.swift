import SwiftUI

/// Shareable battery report card, rendered to an image with ImageRenderer.
/// Only fields present in the log are shown.
struct ReportCardView: View {
    let record: BatteryRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "bolt.heart.fill")
                    .font(.title2)
                    .foregroundColor(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("BattCheck 电池体检报告")
                        .font(.headline)
                    Text(record.date, style: .date)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            if let health = record.healthPercent {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(String(format: "%.1f", health))
                        .font(.system(size: 54, weight: .bold, design: .rounded))
                        .foregroundColor(healthColor(health))
                    Text("% 健康度")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
            }

            VStack(spacing: 10) {
                if let nominal = record.nominalCapacity {
                    row("实际容量", "\(nominal) mAh")
                }
                if let design = record.designCapacity {
                    row("设计容量", "\(design) mAh")
                }
                if let fcc = record.maximumFCC {
                    row("原始满充容量", "\(fcc) mAh")
                }
                if let cycles = record.cycleCount {
                    row("循环次数", "\(cycles) 次")
                }
                if let avg = record.averageTemperature {
                    row("平均温度", String(format: "%.1f °C", avg))
                }
                if let max = record.maximumTemperature {
                    row("历史最高温度", String(format: "%.1f °C", max))
                }
            }

            Text("数据来源：iOS Analytics 系统日志 · BattCheck 本地解析")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(24)
        .frame(width: 360)
        .background(Color(.systemBackground))
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundColor(.secondary)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .font(.subheadline)
    }

    private func healthColor(_ health: Double) -> Color {
        switch health {
        case 90...: return .green
        case 80..<90: return .orange
        default: return .red
        }
    }
}
