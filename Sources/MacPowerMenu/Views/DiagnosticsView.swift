import SwiftUI

struct DiagnosticsView: View {
    @ObservedObject var sampler: SamplingService

    private var snapshot: TelemetrySnapshot { sampler.snapshot }

    var body: some View {
        List(snapshot.diagnostics) { metric in
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Label(metric.name, systemImage: metric.isValid ? "checkmark.circle" : "exclamationmark.circle")
                        .foregroundStyle(metric.isValid ? .primary : .secondary)
                    Spacer()
                    Text(metric.normalizedValue + (metric.normalizedValue == "Unavailable" ? "" : " \(metric.unit)"))
                        .monospacedDigit()
                }
                LabeledContent("Raw", value: metric.rawValue)
                LabeledContent("Source", value: metric.source.rawValue)
                LabeledContent("Updated", value: metric.updatedAt.formatted(date: .omitted, time: .standard))
            }
            .font(.callout)
            .padding(.vertical, 5)
        }
        .navigationTitle("Diagnostics")
        .frame(minWidth: 520, minHeight: 320)
    }
}
