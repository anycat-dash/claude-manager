import SwiftUI
import AppKit

struct NewSessionSheet: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var directory: String = ""
    @State private var asWorktree: Bool = false
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New Claude Session")
                .font(.headline)

            Text("This name is used for the tmux session and the Claude session (claude -n).")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            TextField("session name", text: $name)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(submit)

            VStack(alignment: .leading, spacing: 6) {
                Text("Directory")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Text(displayDirectory)
                        .font(.system(size: 12, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Theme.color(Theme.bgDark))
                        )
                    Button("Choose\u{2026}", action: chooseDirectory)
                }
            }

            Toggle("Start as worktree", isOn: $asWorktree)
                .help("Create a git worktree (on a new branch) in the selected directory and start the session there.")

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Create", action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
        .onAppear {
            focused = true
            if directory.isEmpty { directory = state.defaultCwd }
        }
    }

    private var trimmed: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var displayDirectory: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if directory == home { return "~" }
        if directory.hasPrefix(home + "/") { return "~" + directory.dropFirst(home.count) }
        return directory
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: directory)
        if panel.runModal() == .OK, let url = panel.url {
            directory = url.path
            state.defaultCwd = url.path
        }
    }

    private func submit() {
        guard !trimmed.isEmpty else { return }
        errorMessage = nil
        if let error = state.createNew(name: trimmed, cwd: directory, asWorktree: asWorktree) {
            errorMessage = error
            return
        }
        dismiss()
    }
}
