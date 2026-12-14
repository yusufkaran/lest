import SwiftUI
import LestCore

/// Callbacks that connect task headers in the list to panel-level state (collapse state and the
/// add bar target).
struct TaskSectionActions {
    let isCollapsed: (_ project: String, _ task: TaskGroup) -> Bool
    let toggleCollapsed: (_ project: String, _ task: TaskGroup) -> Void
    let quickAdd: (_ project: String, _ taskPath: [String]) -> Void
    let startNewSubtask: (_ project: String, _ parentPath: [String]) -> Void
    let renameTask: (_ project: String, _ oldPath: [String], _ newName: String) -> Void
}

/// One task breakdown inside a project card, rendered recursively for nested sub-breakdowns.
struct TaskSection: View {
    let project: String
    let task: TaskGroup
    let availableTasks: [[String]]
    let depth: Int
    let forceExpanded: Bool
    let model: AppModel
    let actions: TaskSectionActions

    @State private var isHeaderHovered = false
    @State private var isRenaming = false
    @State private var draftName = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var projectColor: Color { Theme.color(forProject: project) }
    private var collapsed: Bool { !forceExpanded && actions.isCollapsed(project, task) }

    var body: some View {
        if depth == 0 {
            mainTaskCard
        } else {
            subTaskBranch
        }
    }

    private var mainTaskCard: some View {
        VStack(alignment: .leading, spacing: Theme.textSpacing) {
            header
            if !collapsed {
                contents
            }
        }
        .padding(Theme.nestedCardPadding)
        .background(Color.primary.opacity(0.035), in: .rect(cornerRadius: Theme.nestedCardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.nestedCardRadius)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.75)
        }
    }

    private var subTaskBranch: some View {
        HStack(alignment: .top, spacing: Theme.rowPadding) {
            Capsule()
                .fill(projectColor.opacity(0.32))
                .frame(width: Theme.guideLineWidth)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: Theme.textSpacing) {
                header
                if !collapsed {
                    contents
                }
            }
        }
        .padding(.leading, Theme.indentWidth)
        .padding(.top, Theme.chipSpacing)
    }

    private var header: some View {
        HStack(spacing: Theme.chipSpacing) {
            if isRenaming {
                if depth == 0 {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(projectColor)
                        .frame(width: Theme.accentBarWidth, height: Theme.accentBarHeight)
                }
                InlineRenameField(
                    placeholder: "Task name",
                    font: depth == 0 ? .subheadline.weight(.semibold) : .callout.weight(.medium),
                    text: $draftName,
                    canCommit: !TaskPath.parse(draftName).isEmpty,
                    onCommit: commitRename,
                    onCancel: cancelRename
                )
            } else {
                Button(action: toggleCollapse) {
                    HStack(spacing: Theme.chipSpacing) {
                        if !forceExpanded {
                            PhosphorIcon(.caretDownBold, size: depth == 0 ? 9 : 8.5)
                                .foregroundStyle(.tertiary)
                                .rotationEffect(.degrees(collapsed ? -90 : 0))
                                .animation(reduceMotion ? nil : Theme.animation, value: collapsed)
                        }
                        if depth == 0 {
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(projectColor)
                                .frame(width: Theme.accentBarWidth, height: Theme.accentBarHeight)
                        }
                        Text(task.name)
                            .font(depth == 0 ? .subheadline : .callout)
                            .fontWeight(depth == 0 ? .semibold : .medium)
                            .foregroundStyle(depth == 0 ? .primary : .secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(forceExpanded)

                Button(action: addNoteHere) {
                    PhosphorIcon(.plusBold, size: 10)
                        .frame(width: 20, height: 20)
                        .background(.quaternary.opacity(isHeaderHovered ? 1 : 0), in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .opacity(isHeaderHovered ? 1 : 0)
                .help("Add note to \(task.name)")
                .accessibilityLabel("Add note to \(task.name)")

                if depth == 0 {
                    Text(task.openCount, format: .number)
                        .font(.caption)
                        .bold()
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(.quaternary, in: .capsule)
                        .accessibilityLabel(openNotesLabel(task.openCount))
                } else {
                    Text(task.openCount, format: .number)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                        .padding(.trailing, 2)
                        .accessibilityLabel(openNotesLabel(task.openCount))
                }
            }
        }
        .padding(.horizontal, Theme.compactRowPadding)
        .padding(.vertical, depth == 0 ? Theme.compactRowPadding : 4)
        .background(.quaternary.opacity(isHeaderHovered && !isRenaming ? 0.55 : 0), in: .rect(cornerRadius: Theme.rowRadius - 2))
        .onHover { isHeaderHovered = $0 }
        .contextMenu {
            Button("Rename…", action: startRenaming)
            Button("Add Note Here", action: addNoteHere)
            Button("Add Sub-task…", action: addSubtask)
            Divider()
            Button(depth == 0 ? "Move Notes to Project" : "Move Notes to Parent", action: ungroup)
        }
    }

    @ViewBuilder
    private var contents: some View {
        ForEach(task.open) { note in
            NoteRow(note: note, availableTasks: availableTasks, model: model)
        }
        ForEach(task.children) { child in
            TaskSection(
                project: project,
                task: child,
                availableTasks: availableTasks,
                depth: depth + 1,
                forceExpanded: false,
                model: model,
                actions: actions
            )
        }
    }

    private func toggleCollapse() {
        guard !forceExpanded else { return }
        if reduceMotion {
            actions.toggleCollapsed(project, task)
        } else {
            withAnimation(Theme.animation) {
                actions.toggleCollapsed(project, task)
            }
        }
    }

    private func addNoteHere() {
        actions.quickAdd(project, task.path)
    }

    private func addSubtask() {
        actions.startNewSubtask(project, task.path)
    }

    private func startRenaming() {
        draftName = task.name
        isRenaming = true
    }

    private func commitRename() {
        guard isRenaming else { return }
        let value = draftName
        isRenaming = false
        actions.renameTask(project, task.path, value)
    }

    private func cancelRename() {
        isRenaming = false
    }

    private func ungroup() {
        model.ungroupTask(task.path, in: project)
    }
}
