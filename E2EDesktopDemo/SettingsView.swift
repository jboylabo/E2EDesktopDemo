import SwiftUI

struct SettingsView: View {
    @Bindable var store: InspectorStore

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Simulator & Inspector Settings")
                    .font(.headline)
                    .accessibilityIdentifier("settings-heading")
                Text("Configure local webhook simulation behavior for new events.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("Simulated Error Rate")
                    .font(.subheadline.weight(.semibold))

                Picker("Simulated Error Rate", selection: $store.errorRate) {
                    ForEach(ErrorRateOption.allCases) { option in
                        Text(option.label).tag(option)
                    }
                }
                .pickerStyle(.radioGroup)
                .horizontalRadioGroupLayout()
                .accessibilityIdentifier("settings-error-rate-picker")
            }

            VStack(alignment: .leading, spacing: 10) {
                Toggle("Include Trace Metadata", isOn: $store.includeTraceMetadata)
                    .toggleStyle(.checkbox)
                    .accessibilityIdentifier("settings-include-trace-toggle")

                Toggle("Auto-select Simulated Events", isOn: $store.autoSelectSimulatedEvents)
                    .toggleStyle(.checkbox)
                    .accessibilityIdentifier("settings-auto-select-toggle")
            }

            Divider()

            HStack {
                Text(store.settingsBadgeText)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings-current-summary")
                Spacer()
            }
        }
        .padding(24)
        .frame(width: 440, height: 280, alignment: .topLeading)
    }
}
