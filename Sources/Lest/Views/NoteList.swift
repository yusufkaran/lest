import SwiftUI
import LestCore

/// The notes, one card per project. The panel grows with the list up to a limit, then scrolls.
struct NoteList: View {
    let groups: [ProjectGroup]
    let isolatedTaskName: String?
    let hasAnyNotes: Bool
    let model: AppModel
    let taskActions: TaskSectionActions
    let onRenameProject: (_ oldName: String, _ newName: String) -> Void
    let onNewTask: (_ project: String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if groups.isEmpty {
            EmptyState(hasAnyNotes: hasAnyNotes)
        } else {
            ScrollView {
                VStack(spacing: Theme.cardSpacing) {
                    ForEach(groups) { group in
                        ProjectSection(
                            group: group,
                            availableTasks: model.taskPaths(for: group.name),
                            isolatedTaskName: isolatedTaskName,
                            model: model,
                            taskActions: taskActions,
                            onRenameProject: { onRenameProject(group.name, $0) },
                            onNewTask: { onNewTask(group.name) }
                        )
                    }
                }
                .padding(.horizontal, Theme.padding)
                .animation(reduceMotion ? nil : Theme.animation, value: groups)
            }
            .scrollIndicators(.never)
            .frame(maxHeight: Theme.listMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
