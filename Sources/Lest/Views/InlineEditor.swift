import SwiftUI
import LestCore

/// Compact single-line inline editor used when renaming a project or task, or naming a new
/// destination from a right-click menu.
struct InlineRenameField: View {
    let placeholder: String
    let font: Font
    @Binding var text: String
    let canCommit: Bool
    let onCommit: () -> Void
    let onCancel: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: Theme.chipSpacing) {
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(font)
                .focused($isFocused)
                .onSubmit(submitIfValid)
                .onExitCommand(perform: onCancel)

            Button(action: submitIfValid) {
                PhosphorIcon(.checkBold, size: 10)
                    .foregroundStyle(canCommit ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .frame(width: 20, height: 20)
                    .background(canCommit ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.quaternary), in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .disabled(!canCommit)
            .help("Save")
            .accessibilityLabel("Save")

            Button(action: onCancel) {
                PhosphorIcon(.plusBold, size: 9)
                    .rotationEffect(.degrees(45))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .background(.quaternary, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .help("Cancel")
            .accessibilityLabel("Cancel")
        }
        .padding(.leading, Theme.itemSpacing)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .background(.quaternary, in: .capsule)
        .task {
            // Context menus restore previous focus right after closing; wait a beat before claiming it.
            try? await Task.sleep(for: .milliseconds(30))
            isFocused = true
        }
    }

    private func submitIfValid() {
        guard canCommit else { return }
        onCommit()
    }
}

/// Multi-line inline editor for editing a note's text right inside its row.
struct InlineNoteEditor: View {
    @Binding var text: String
    let onCommit: () -> Void
    let onCancel: () -> Void

    @FocusState private var isFocused: Bool

    private var canCommit: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.chipSpacing) {
            TextField("Note", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...8)
                .focused($isFocused)
                .onSubmit(submitIfValid)
                .onExitCommand(perform: onCancel)
                .padding(.horizontal, Theme.rowPadding)
                .padding(.vertical, 6)
                .background(.quaternary, in: .rect(cornerRadius: Theme.controlRadius))

            HStack(spacing: Theme.chipSpacing) {
                Spacer(minLength: 0)
                Button("Cancel", action: onCancel)
                    .buttonStyle(.plain)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Theme.rowPadding)
                    .padding(.vertical, 3)
                    .contentShape(.capsule)

                Button("Save", action: submitIfValid)
                    .buttonStyle(.plain)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(canCommit ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .padding(.horizontal, Theme.itemSpacing)
                    .padding(.vertical, 3)
                    .background(canCommit ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.quaternary), in: .capsule)
                    .disabled(!canCommit)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(30))
            isFocused = true
        }
    }

    private func submitIfValid() {
        guard canCommit else { return }
        onCommit()
    }
}

/// Shared right-click "Move to Project" and "Move to Task" submenus for both open and completed rows.
struct NoteMoveSubmenus: View {
    let note: Note
    let model: AppModel
    let availableTasks: [[String]]
    let onNewProject: () -> Void
    let onNewTask: () -> Void

    private var projectChoices: [String] {
        var names = model.projectNames
        for name in [note.project, Note.defaultProject] where !names.contains(name) {
            names.append(name)
        }
        return names
    }

    var body: some View {
        Menu("Move to Project") {
            ForEach(projectChoices, id: \.self) { project in
                let isCurrent = TaskPath.sameSegment(project, note.project)
                Button {
                    model.move(note, toProject: project)
                } label: {
                    Text(isCurrent ? "✓ \(project)" : project)
                }
                .disabled(isCurrent)
            }
            Divider()
            Button("New Project…", action: onNewProject)
        }

        Menu("Move to Task") {
            if !note.task.isEmpty {
                Button("No Task (Project Root)") {
                    model.move(note, toTask: [])
                }
                Divider()
            }
            ForEach(availableTasks, id: \.self) { path in
                let isCurrent = TaskPath.equals(path, note.task)
                Button {
                    model.move(note, toTask: path)
                } label: {
                    let title = TaskMenuFormatting.menuTitle(for: path)
                    Text(isCurrent ? "✓ \(title)" : title)
                }
                .disabled(isCurrent)
            }
            if !availableTasks.isEmpty {
                Divider()
            }
            Button("New Task…", action: onNewTask)
        }
    }
}
