import Charts
import SwiftUI

struct HistoryChartView: View {
    let samples: [PowerSample]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Battery power (W)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("+ charging · − discharging")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            if samples.isEmpty {
                ContentUnavailableView("No Samples Yet", systemImage: "chart.xyaxis.line")
                    .frame(height: 130)
            } else {
                Chart(samples) { sample in
                    AreaMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Power", sample.watts)
                    )
                    .foregroundStyle(by: .value("Direction", sample.watts >= 0 ? "Charging" : "Discharging"))
                    .opacity(0.2)

                    LineMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Power", sample.watts)
                    )
                    .foregroundStyle(by: .value("Direction", sample.watts >= 0 ? "Charging" : "Discharging"))
                    .interpolationMethod(.linear)

                    RuleMark(y: .value("Zero", 0))
                        .foregroundStyle(.secondary.opacity(0.6))
                }
                .chartForegroundStyleScale(["Charging": .green, "Discharging": .orange])
                .chartLegend(position: .bottom, spacing: 12)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 3)) {
                        AxisValueLabel(format: .dateTime.hour().minute())
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let watts = value.as(Double.self) {
                                Text("\(watts.formatted(.number.precision(.fractionLength(0)))) W")
                            }
                        }
                    }
                }
                .frame(height: 150)
            }

            Text("Time")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .accessibilityLabel("Recent battery power history")
    }
}
