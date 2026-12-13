# BattCheck

iOS 电池体检工具：读取系统 Analytics 日志，显示真实容量、健康度与循环次数，并追踪衰减趋势。
An iOS battery health checker that parses the system Analytics log to show real capacity, health percentage and cycle count, with degradation trend tracking.

<!-- 截图占位 / Screenshots: 在此添加 App 截图 -->

## 功能 Features

- **真实电池数据**：实际容量（mAh）、设计容量、原始满充容量、健康度 %、循环次数、Qmax、温度（平均/最高/最低）。日志里没有的字段不显示，不造假数据。
- **历史趋势**：多次导入不同日期的日志，本地保存并绘制健康度 / 容量 / 循环次数曲线（Swift Charts），按衰减速度估算健康度降到 80% 的日期（标注为估算）。
- **充电习惯分析**：基于日志中的温度、Qmax 与容量差、循环衰减率给出提示；算不了的不编。
- **体检报告图**：一键生成可分享的报告图片（ImageRenderer）。
- 全部本地解析，不联网、不收集数据。

- Real battery telemetry: nominal capacity (mAh), design capacity, original full-charge capacity, health %, cycle count, Qmax, temperatures. Fields absent from the log are simply not shown.
- History & trends with Swift Charts and a linear estimate of when health reaches 80%.
- Charging-habit notes derived only from fields actually present in the log.
- One-tap shareable report image. Fully offline.

## 原理 How it works

iOS 每晚在充电连 Wi-Fi 时生成一份聚合诊断日志 `Analytics-YYYY-MM-DD-XXXXXX.ips.ca.synced`，里面包含电池电量计的原始遥测数据，键名为 `last_value_*`，例如：

- `last_value_CycleCount` — 循环次数
- `last_value_NominalChargeCapacity` — 当前实际容量（mAh）
- `last_value_MaximumFCC` — 原始满充容量（mAh）
- `last_value_DesignCapacity` — 设计容量（mAh）
- `last_value_MaximumCapacityPercent` — 未平滑的原始健康度
- `last_value_MaximumQmax` — 化学最大容量
- `last_value_MaximumTemperature` / `MinimumTemperature` / `AverageTemperature` — 温度（0.1 °C 为单位）

健康度 = 实际容量 ÷ 设计容量 × 100%。这与社区「Battery Stats」快捷指令解析的是同一份数据。

旧版 iOS 的 `log-aggregated` plist 日志同样支持，解析
`com.apple.ioreport.BatteryCycleCount`、`com.apple.power.battery.nominal_charge_capacity`、
`com.apple.power.battery.design_capacity`、`com.apple.power.battery.MaximumFCC` 等键。

Every night while charging on Wi-Fi, iOS writes an aggregate diagnostic log
`Analytics-YYYY-MM-DD-XXXXXX.ips.ca.synced` containing raw fuel-gauge telemetry
under `last_value_*` keys (listed above). Health % = nominal capacity ÷ design
capacity × 100. Legacy `log-aggregated` plist logs are supported too.

## 使用 Usage

1. 设置 → 隐私与安全性 → 分析与改进，打开「共享 iPhone 分析」（没开过需等一天生成日志）。
2. 进入「分析数据」，找到最新一条 `Analytics-` 开头的文件。
3. 点右上角分享 → 存储到「文件」，然后在 BattCheck 里点右上角导入；也可以直接在分享菜单里用 BattCheck 打开。
4. 隔几天导入新日志，即可在「趋势」页看到衰减曲线。

1. Settings → Privacy & Security → Analytics & Improvements: turn on "Share iPhone Analytics" (wait a day if it was off).
2. Open "Analytics Data" and find the newest `Analytics-` file.
3. Share → Save to Files, then import it in BattCheck, or open it with BattCheck from the share sheet.
4. Import newer logs over time to build the trend charts.

## 安装 Install（自签 Sideload）

本项目不提供签名版。GitHub Actions 会自动编译未签名 IPA（见 Releases / Actions artifacts），用你自己的证书签名后安装（AltStore、SideStore、LiveContainer、证书直签均可）。系统要求 iOS 16+。

No signed build is provided. GitHub Actions builds an unsigned IPA (see Releases / Actions artifacts); sign it with your own certificate (AltStore, SideStore, LiveContainer, etc.). Requires iOS 16+.

## 构建 Build

工程由 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 从 `project.yml` 生成：

```bash
brew install xcodegen
xcodegen generate
open BattCheck.xcodeproj
```

## 免责声明 Disclaimer

电池数据来自系统日志的原始遥测值，与「设置 → 电池」里平滑后的百分比可能有 1–4% 差异。趋势估算为线性外推，仅供参考。

Values come from raw system-log telemetry and may differ by 1–4% from the smoothed percentage in Settings. Trend estimates are linear extrapolations, for reference only.

## License

MIT © taiyang001
