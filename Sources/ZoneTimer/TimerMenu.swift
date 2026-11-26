import SwiftUI

struct TimerMenu: View {
    @ObservedObject var timer: MenuBarTimer

    private var isRunning: Bool {
        if case .running = timer.countdown.state { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: timer.toggle) {
                Label(timer.countdown.state.actionTitle, systemImage: isRunning ? "pause.fill" : "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .controlSize(.large)

            VStack(alignment: .leading, spacing: 6) {
                Text("Duration")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)

                durationRow([.five, .fifteen, .thirty])
                durationRow([.fortyFive, .sixty, .nextHour])
            }
        }
        .padding(14)
        .frame(width: 264)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func durationRow(_ presets: [Preset]) -> some View {
        Picker("Duration", selection: Binding<Preset?>(
            get: {
                let selected = timer.countdown.preset
                return presets.contains(selected) ? selected : nil
            },
            set: { preset in
                if let preset { timer.selectPreset(preset) }
            }
        )) {
            ForEach(presets, id: \.self) { preset in
                Group {
                    if preset == .nextHour {
                        let clock = NSImage(systemSymbolName: "clock", accessibilityDescription: "Till next hour")
                        (clock.map { Image(nsImage: $0) } ?? Image(systemName: "clock"))
                            .accessibilityLabel("Till next hour")
                            .help("Till next hour")
                    } else {
                        Text("\(preset.rawValue) min")
                            .accessibilityLabel("\(preset.rawValue) minutes")
                    }
                }
                .tag(Optional(preset))
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
    }
}
