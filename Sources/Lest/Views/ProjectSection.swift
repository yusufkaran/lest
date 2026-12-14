import SwiftUI
import LestCore

/// One project's notes as a card, with optional nested task breakdowns.
struct ProjectSection: View {
    let group: ProjectGroup
    let availableTasks: [[String]]
    let isolatedTaskName: String?
    let model: AppModel
    let taskActions: TaskSectionActions
    let onRenameProject: (_ newName: String) -> Void
    let onNewTask: () -> Void

    private var openTasks: [TaskGroup] { group.openTasks }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.textSpacing) {
            ProjectHeader(group: group, onRename: onRenameProject, onNewTask: onNewTask)

            if openTasks.isEmpty {
                directNotes
            } else if group.tasksLeadOpenActivity {
                taskSections
                if !group.directOpen.isEmpty {
                    directNotes
                        .padding(.top, Theme.chipSpacing)
                }
            } else {
                directNotes
                taskSections
                    .padding(.top, group.directOpen.isEmpty ? 0 : Theme.chipSpacing)
            }
        }
        .padding(Theme.cardPadding)
        .background(.quinary, in: .rect(cornerRadius: Theme.cardRadius))
    }

    @ViewBuilder
    private var directNotes: some View {
        ForEach(group.directOpen) { note in
            NoteRow(note: note, availableTasks: availableTasks, model: model)
        }
    }

    private var taskSections: some View {
        VStack(alignment: .leading, spacing: Theme.chipSpacing) {
            ForEach(openTasks) { task in
                TaskSection(
                    project: group.name,
                    task: task,
                    availableTasks: availableTasks,
                    depth: 0,
                    forceExpanded: isolatedTaskName.map { $0.caseInsensitiveCompare(task.name) == .orderedSame } ?? false,
                    model: model,
                    actions: taskActions
                )
            }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
    }
}
