import SwiftUI
import LestCore

/// A completed note, with its project and the time it was completed.
struct CompletedRow: View {
    let note: Note
    let model: AppModel

    private enum InlineAction {
        case editText
        case newProject
        case newTask
    }

    @State private var isHovered = false
    @State private var inlineAction: InlineAction?
    @State private var draftInput = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.chipSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.itemSpacing) {
                Button(action: reopen) {
                    PhosphorIcon(.checkCircleFill, size: Theme.checkboxSize)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.color(forProject: note.project))
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - Theme.checkboxBaselineOffset }
                .help("Reopen")
                .accessibilityLabel("Reopen")

                if inlineAction == .editText {
                    InlineNoteEditor(
                        text: $draftInput,
                        onCommit: commitEdit,
                        onCancel: cancelInlineAction
                    )
                } else {
                    VStack(alignment: .leading, spacing: Theme.textSpacing) {
                        Text(note.text)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: Theme.chipSpacing) {
                            Circle()
                                .fill(Theme.color(forProject: note.project))
                                .frame(width: Theme.dotSize, height: Theme.dotSize)
                            Text(note.locationLabel)
                                .lineLimit(1)
                            if let doneAt = note.doneAt {
                                Text("·")
                                Text(doneAt, format: .dateTime.hour().minute())
                                    .monospacedDigit()
                            }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                    }

                    Spacer(minLength: 0)

                    Button(action: delete) {
                        PhosphorIcon(.trash)
                            .frame(width: Theme.checkboxSize, height: Theme.checkboxSize)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .opacity(isHovered ? 1 : 0)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - Theme.checkboxBaselineOffset }
                    .accessibilityLabel("Delete")
                }
            }

            if inlineAction == .newProject {
                InlineRenameField(
                    placeholder: "Project name",
                    font: .callout,
                    text: $draftInput,
                    canCommit: !draftInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    onCommit: commitNewProject,
                    onCancel: cancelInlineAction
                )
                .padding(.leading, Theme.checkboxSize + Theme.itemSpacing)
            } else if inlineAction == .newTask {
                InlineRenameField(
                    placeholder: "Task or Task / Sub-task",
                    font: .callout,
                    text: $draftInput,
                    canCommit: !TaskPath.parse(draftInput).isEmpty,
                    onCommit: commitNewTask,
                    onCancel: cancelInlineAction
                )
                .padding(.leading, Theme.checkboxSize + Theme.itemSpacing)
            }
        }
        .padding(Theme.rowPadding)
        .background(.quaternary.opacity(isHovered && inlineAction == nil ? 1 : 0), in: .rect(cornerRadius: Theme.rowRadius))
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("Edit…", action: startEditing)
            Button("Reopen", action: reopen)
            Button("Copy", action: copy)
            Divider()
            NoteMoveSubmenus(
                note: note,
                model: model,
                availableTasks: model.taskPaths(for: note.project),
                onNewProject: startMovingToNewProject,
                onNewTask: startMovingToNewTask
            )
            Divider()
            Button("Delete", role: .destructive, action: delete)
        }
    }

    private func reopen() {
        model.toggle(note)
    }

    private func delete() {
        model.delete(note)
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(note.text, forType: .string)
    }

    private func startEditing() {
        draftInput = note.text
        inlineAction = .editText
    }

    private func startMovingToNewProject() {
        draftInput = note.project
        inlineAction = .newProject
    }

    private func startMovingToNewTask() {
        draftInput = TaskPath.format(note.task)
        inlineAction = .newTask
    }

    private func commitEdit() {
        let value = draftInput
        inlineAction = nil
        model.edit(note, text: value)
    }

    private func commitNewProject() {
        let value = draftInput
        inlineAction = nil
        model.move(note, toProject: value)
    }

    private func commitNewTask() {
        let parsed = TaskPath.parse(draftInput)
        inlineAction = nil
        guard !parsed.isEmpty else { return }
        model.move(note, toTask: parsed)
    }

    private func cancelInlineAction() {
        inlineAction = nil
    }
}
