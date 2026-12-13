import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var store: RecordStore
    @State private var showingImporter = false
    @State private var errorMessage: String?
    @State private var shareItem: ShareItem?

    var body: some View {
        NavigationStack {
            List {
                if let latest = store.latest {
                    summarySection(latest)
                    detailSection(latest)
                    habitsSection(latest)
                    shareSection(latest)
                } else {
                    emptySection
                }
                howToSection
            }
            .navigationTitle("BattCheck")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingImporter = true
                    } label: {
                        Label("导入日志", systemImage: "square.and.arrow.down")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink {
                        TrendView(store: store)
                    } label: {
                        Label("趋势", systemImage: "chart.xyaxis.line")
                    }
                }
            }
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: [.data, .text, .json, .plainText],
                          allowsMultipleSelection: true) { result in
                handleImport(result)
            }
            .onOpenURL { url in
                importFile(url)
            }
            .alert("导入失败", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
            .sheet(item: $shareItem) { item in
                ActivityView(items: [item.image])
            }
        }
    }

    // MARK: - Sections

    private var emptySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("还没有电池数据")
                    .font(.headline)
                Text("导入一份 iOS Analytics 日志，就能看到真实容量、健康度和循环次数。多次导入不同日期的日志后，还能看衰减趋势。")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Button {
                    showingImporter = true
                } label: {
                    Label("导入 Analytics 日志", systemImage: "doc.badge.plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.vertical, 4)
        }
    }

    private func summarySection(_ record: BatteryRecord) -> some View {
        Section {
            HStack(spacing: 20) {
                if let health = record.healthPercent {
                    ZStack {
                        Circle()
                            .stroke(Color.gray.opacity(0.2), lineWidth: 10)
                        Circle()
                            .trim(from: 0, to: min(max(health / 100, 0), 1))
                            .stroke(healthColor(health),
                                    style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 0) {
                            Text(String(format: "%.1f", health))
                                .font(.title2.bold())
                            Text("%")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(width: 96, height: 96)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(verdict(for: record))
                        .font(.headline)
                    Text("日志日期：\(record.date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if let cycles = record.cycleCount {
                        Text("循环 \(cycles) 次")
                            .font(.subheadline)
                    }
                }
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }

    private func detailSection(_ record: BatteryRecord) -> some View {
        Section("电池详情") {
            if let nominal = record.nominalCapacity {
                row("实际容量", "\(nominal) mAh")
            }
            if let design = record.designCapacity {
                row("设计容量", "\(design) mAh")
            }
            if let fcc = record.maximumFCC {
                row("原始满充容量", "\(fcc) mAh")
            }
            if let relative = record.relativeToFCCPercent {
                row("相对原始容量", String(format: "%.1f%%", relative))
            }
            if let percent = record.maximumCapacityPercent {
                row("日志原始健康度", "\(percent)%")
            }
            if let qmax = record.maximumQmax {
                row("化学最大容量 Qmax", "\(qmax) mAh")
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
            if let min = record.minimumTemperature {
                row("历史最低温度", String(format: "%.1f °C", min))
            }
            if let flash = record.flashWriteCount {
                row("电量计写入次数", "\(flash)")
            }
        }
    }

    /// Charging-habit notes derived only from fields actually in the log.
    private func habitsSection(_ record: BatteryRecord) -> some View {
        let notes = habitNotes(for: record)
        return Section("充电习惯分析") {
            if notes.isEmpty {
                Text("这份日志里没有温度等习惯相关字段，无法分析。导入更新的 Analytics 日志试试。")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ForEach(notes, id: \.self) { note in
                    Label(note, systemImage: "lightbulb")
                        .font(.subheadline)
                }
            }
            if let perMonth = store.cyclesPerMonth {
                row("平均每月循环", String(format: "%.1f 次", perMonth))
            }
        }
    }

    private func shareSection(_ record: BatteryRecord) -> some View {
        Section {
            Button {
                Task { @MainActor in
                    if let image = renderReport(record) {
                        shareItem = ShareItem(image: image)
                    }
                }
            } label: {
                Label("生成体检报告图", systemImage: "square.and.arrow.up")
            }
        }
    }

    private var howToSection: some View {
        Section("怎么拿到日志") {
            Text("1. 设置 → 隐私与安全性 → 分析与改进，打开「共享 iPhone 分析」（没开过要等一天生成日志）。")
            Text("2. 进入「分析数据」，找到最新一条 Analytics- 开头的文件。")
            Text("3. 点右上角分享 → 存储到「文件」，再回到 BattCheck 点右上角导入；也可以直接在分享菜单里用 BattCheck 打开。")
        }
        .font(.subheadline)
    }

    // MARK: - Helpers

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
    }

    private func healthColor(_ health: Double) -> Color {
        switch health {
        case 90...: return .green
        case 80..<90: return .orange
        default: return .red
        }
    }

    private func verdict(for record: BatteryRecord) -> String {
        guard let health = record.healthPercent else { return "已导入日志" }
        switch health {
        case 95...: return "电池状态优秀"
        case 90..<95: return "电池状态良好"
        case 85..<90: return "轻度老化，正常使用"
        case 80..<85: return "明显老化，留意续航"
        default: return "已低于 80%，建议考虑换电池"
        }
    }

    private func habitNotes(for record: BatteryRecord) -> [String] {
        var notes: [String] = []
        if let avg = record.averageTemperature {
            if avg > 35 {
                notes.append(String(format: "平均温度 %.1f °C 偏高，长期高温会加速衰减，尽量别边充边玩大型游戏。", avg))
            } else if avg >= 26 {
                notes.append(String(format: "平均温度 %.1f °C，处于正常区间。", avg))
            } else {
                notes.append(String(format: "平均温度 %.1f °C，偏凉爽，对电池友好。", avg))
            }
        }
        if let max = record.maximumTemperature, max >= 40 {
            notes.append(String(format: "历史最高温度到过 %.1f °C，高温对锂电池损伤明显，充电时尽量避开暴晒和厚壳。", max))
        }
        if let gap = record.qmaxGapPercent, gap >= 5 {
            notes.append(String(format: "可用容量比化学最大容量低 %.1f%%，内阻可能偏高，大负载时掉电会更明显。", gap))
        }
        if let cycles = record.cycleCount, let health = record.healthPercent,
           cycles > 0, health >= 80 {
            let per100 = (100 - health) / Double(cycles) * 100
            notes.append(String(format: "平均每 100 次循环健康度约下降 %.1f 个百分点。", per100))
        }
        return notes
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            urls.forEach(importFile)
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func importFile(_ url: URL) {
        do {
            let record = try AnalyticsParser.parse(fileAt: url)
            store.add(record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func renderReport(_ record: BatteryRecord) -> UIImage? {
        let renderer = ImageRenderer(content: ReportCardView(record: record))
        renderer.scale = 3
        return renderer.uiImage
    }
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
