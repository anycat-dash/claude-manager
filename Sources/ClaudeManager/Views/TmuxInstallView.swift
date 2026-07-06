import SwiftUI

struct TmuxInstallView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("tmux is required", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)

            Text("Claude Manager runs each session inside tmux, which isn't installed. Install it with Homebrew to continue.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !state.installLog.isEmpty {
                ScrollView {
                    Text(state.installLog)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(height: 160)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            HStack {
                Button("Recheck") {
                    state.tmuxPath = TmuxDetector.resolve()
                    state.needsTmuxInstall = (state.tmuxPath == nil)
                    if !state.needsTmuxInstall { state.refresh() }
                }
                Spacer()
                Button {
                    state.installTmux()
                } label: {
                    if state.installing {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Install tmux")
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(state.installing)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}
