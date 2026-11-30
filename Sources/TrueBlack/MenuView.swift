import SwiftUI

struct MenuView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("TrueBlack").font(.headline)
                    Text(state.isEnabled ? "Active" : "Paused")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Enabled", isOn: $state.isEnabled)
                    .toggleStyle(.switch)
                    .labelsHidden()
            }

            Divider()

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Make near-black pure black", isOn: $state.crushEnabled)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Aggressiveness")
                            Spacer()
                            Text("\(Int((state.aggressiveness * 100).rounded()))%")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $state.aggressiveness, in: 0...1) {
                            EmptyView()
                        } minimumValueLabel: {
                            Image(systemName: "circle.lefthalf.filled").imageScale(.small)
                        } maximumValueLabel: {
                            Image(systemName: "circle.fill").imageScale(.small)
                        }

                        // Live preview: the real display curve is applied to this
                        // strip too, so its left part turns solid black.
                        LinearGradient(colors: [.black, .white], startPoint: .leading, endPoint: .trailing)
                            .frame(height: 14)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.quaternary))

                        Text("Tones darker than \(Int((state.threshold * 100).rounded()))% become pure black")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Toggle("Keep text bright", isOn: $state.keepTextBright)
                            .help("Lifts grey and white tones so text stays crisp at high aggressiveness")
                    }
                    .padding(.leading, 20)
                    .disabled(!state.crushEnabled)
                    .opacity(state.crushEnabled ? 1 : 0.5)
                }

                Toggle("Black wallpaper", isOn: $state.blackWallpaper)
            }
            .disabled(!state.isEnabled)
            .opacity(state.isEnabled ? 1 : 0.5)

            Divider()

            Button("Quit TrueBlack") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .padding(16)
        .frame(width: 290)
    }
}
