import SwiftUI
import LestCore

/// Adds a note by hand: type, pick the project and optional task breakdown, press Return.
struct AddNoteBar: View {
    let projects: [String]
    let tasks: [[String]]
    @Binding var project: String
    @Binding var task: [String]
    let presentation: PanelPresentation
    let intent: AddNoteIntent?
    let onAdd: (_ text: String, _ project: String, _ task: [String]) -> Void

    @State private var text = ""
    @FocusState private var focus: AddNoteField?

    private var canSubmit: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var placeholder: String {
        if let leaf = task.last {
            return "New note in \(leaf)…"
        }
        return "New note…"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.rowPadding) {
            HStack(spacing: Theme.rowPadding) {
                PhosphorIcon(.plusBold, size: Theme.smallIconSize)
                    .foregroundStyle(.secondary)
                TextField(placeholder, text: $text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .focused($focus, equals: .note)
                    .onSubmit(submit)
                Button(action: submit) {
                    PhosphorIcon(.arrowUpBold, size: Theme.smallIconSize)
                        .foregroundStyle(canSubmit ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                        .frame(width: Theme.sendButtonSize, height: Theme.sendButtonSize)
                        .background(canSubmit ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.quaternary), in: .circle)
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
                .accessibilityLabel("Add note")
            }

            HStack(spacing: Theme.chipSpacing) {
                ProjectChooser(projects: projects, project: $project, focus: $focus)
                TaskChooser(
                    tasks: tasks,
                    projectColor: Theme.color(forProject: project),
                    task: $task,
                    focus: $focus,
                    intent: intent
                )
                Spacer(minLength: 0)
            }
        }
        .padding(.leading, Theme.padding)
        .padding(.trailing, Theme.rowPadding)
        .padding(.vertical, Theme.rowPadding)
        .background(.quinary, in: .rect(cornerRadius: Theme.cardRadius))
        .onChange(of: presentation.count) { focusNote() }
        .onChange(of: intent) {
            if case .focusNote = intent?.action { focusNote() }
        }
        // Coming back from the completed notes page rebuilds the bar.
        .onAppear(perform: focusNote)
    }

    /// Opening the panel should be enough to start typing a note.
    private func focusNote() {
        focus = .note
    }

    private func submit() {
        onAdd(text, project, task)
        text = ""
        focus = .note
    }
}
