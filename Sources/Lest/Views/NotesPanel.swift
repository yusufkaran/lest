import SwiftUI
import LestCore

/// The window that opens under the menu bar item: the open notes, or the completed ones on a
/// page of their own.
struct NotesPanel: View {
    let model: AppModel
    let loginItem: LoginItem
    let presentation: PanelPresentation

    @AppStorage("targetProject") private var targetProject = Note.defaultProject
    @AppStorage("targetTask") private var storedTargetTask = ""
    @AppStorage("collapsedTasks") private var storedCollapsedTasks = ""
    @State private var filter: String?
    @State private var taskFilter: TaskFilter = .all
    @State private var addIntent: AddNoteIntent?

    /// Projects with open notes. Completed notes stay off this page.
    private var listedGroups: [ProjectGroup] {
        model.groups.compactMap(\.openOnly)
    }

    private var projectFilteredGroups: [ProjectGroup] {
        listedGroups.filter { filter == nil || $0.name == filter }
    }

    /// The single visible project when either narrowed by chip or the only project with open notes.
    private var focusedProject: ProjectGroup? {
        projectFilteredGroups.count == 1 ? projectFilteredGroups[0] : nil
    }

    private var visibleGroups: [ProjectGroup] {
        guard let single = focusedProject, !single.openTasks.isEmpty else {
            return projectFilteredGroups
        }
        switch taskFilter {
        case .all:
            return [single]
        case .task(let name):
            return single.filtering(taskPrefix: [name]).map { [$0] } ?? [single]
        case .ungrouped:
            return single.directNotesOnly().map { [$0] } ?? [single]
        }
    }

    private var isolatedTaskName: String? {
        guard focusedProject != nil, case .task(let name) = taskFilter else { return nil }
        return name
    }

    private var targetProjectBinding: Binding<String> {
        Binding(
            get: { targetProject },
            set: { newProject in
                if newProject != targetProject {
                    targetProject = newProject
                    storedTargetTask = ""
                }
            }
        )
    }

    private var targetTaskBinding: Binding<[String]> {
        Binding(
            get: { TaskPath.parse(storedTargetTask) },
            set: { storedTargetTask = TaskPath.format($0) }
        )
    }

    private var taskActions: TaskSectionActions {
        TaskSectionActions(
            isCollapsed: isTaskCollapsed,
            toggleCollapsed: toggleTaskCollapsed,
            quickAdd: quickAdd,
            startNewSubtask: startNewSubtask,
            renameTask: renameTask
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.blockSpacing) {
            if presentation.showsCompleted {
                completedPage
            } else {
                notesPage
            }
        }
        .padding(.vertical, Theme.padding)
        .frame(width: Theme.panelWidth)
        .fontDesign(.rounded)
        .environment(\.locale, Locale(identifier: "en"))
        .onChange(of: loginItem.isEnabled) { loginItem.apply() }
        .onChange(of: filter) { handleProjectFilterChange() }
        .onChange(of: taskFilter) { handleTaskFilterChange() }
        .onChange(of: listedGroups) { clearStaleFilters() }
    }

    @ViewBuilder private var notesPage: some View {
        PanelHeader(model: model, loginItem: loginItem, onShowCompleted: showCompleted)
            .padding(.horizontal, Theme.padding)
        if listedGroups.count > 1 {
            ProjectFilterBar(groups: listedGroups, filter: $filter)
        }
        if let single = focusedProject, !single.openTasks.isEmpty {
            TaskFilterBar(group: single, filter: $taskFilter)
        }
        errorBanner
        NoteList(
            groups: visibleGroups,
            isolatedTaskName: isolatedTaskName,
            hasAnyNotes: !model.groups.isEmpty,
            model: model,
            taskActions: taskActions,
            onRenameProject: renameProject,
            onNewTask: startNewTask
        )
        AddNoteBar(
            projects: model.projectNames,
            tasks: model.taskPaths(for: targetProject),
            project: targetProjectBinding,
            task: targetTaskBinding,
            presentation: presentation,
            intent: addIntent,
            onAdd: model.add
        )
        .padding(.horizontal, Theme.padding)
    }

    @ViewBuilder private var completedPage: some View {
        CompletedHeader(count: model.doneCount, onBack: showOpenNotes)
            .padding(.horizontal, Theme.padding)
        errorBanner
        CompletedList(days: model.completedDays, model: model)
    }

    @ViewBuilder private var errorBanner: some View {
        if let message = model.errorMessage ?? loginItem.errorMessage {
            ErrorBanner(message: message)
                .padding(.horizontal, Theme.padding)
        }
    }

    private func showCompleted() {
        presentation.showsCompleted = true
    }

    private func showOpenNotes() {
        presentation.showsCompleted = false
    }

    /// While looking at one project, new notes should land in it.
    private func handleProjectFilterChange() {
        taskFilter = .all
        if let filter, targetProject != filter {
            targetProject = filter
            storedTargetTask = ""
        }
    }

    /// While narrowed to one task, new notes should land in that task.
    private func handleTaskFilterChange() {
        switch taskFilter {
        case .task(let name):
            if let single = focusedProject { targetProject = single.name }
            storedTargetTask = TaskPath.format([name])
        case .all, .ungrouped:
            storedTargetTask = ""
        }
    }

    private func clearStaleFilters() {
        if let filter, !listedGroups.contains(where: { $0.name == filter }) {
            self.filter = nil
            taskFilter = .all
            return
        }
        guard let single = focusedProject, !single.openTasks.isEmpty else {
            if taskFilter != .all { taskFilter = .all }
            return
        }
        switch taskFilter {
        case .all:
            break
        case .task(let name):
            if !single.openTasks.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                taskFilter = .all
            }
        case .ungrouped:
            if single.directOpen.isEmpty {
                taskFilter = .all
            }
        }
    }

    private func quickAdd(project: String, taskPath: [String]) {
        targetProject = project
        storedTargetTask = TaskPath.format(taskPath)
        addIntent = AddNoteIntent(action: .focusNote)
    }

    private func startNewTask(in project: String) {
        targetProject = project
        storedTargetTask = ""
        addIntent = AddNoteIntent(action: .startNewTask)
    }

    private func startNewSubtask(project: String, parentPath: [String]) {
        targetProject = project
        storedTargetTask = TaskPath.format(parentPath)
        addIntent = AddNoteIntent(action: .startNewSubtask(parent: parentPath))
    }

    private func renameProject(_ oldName: String, to newName: String) {
        guard let renamed = model.renameProject(oldName, to: newName) else { return }
        if targetProject == oldName { targetProject = renamed }
        if filter == oldName { filter = renamed }
    }

    private func renameTask(in project: String, oldPath: [String], to newName: String) {
        guard let renamed = model.renameTask(oldPath, to: newName, in: project) else { return }
        if oldPath.count == 1,
           case .task(let filtered) = taskFilter,
           TaskPath.sameSegment(filtered, oldPath[0]),
           let updatedTop = renamed.first
        {
            taskFilter = .task(updatedTop)
        }
        let currentTarget = TaskPath.parse(storedTargetTask)
        if TaskPath.sameSegment(targetProject, project), TaskPath.matches(currentTarget, prefix: oldPath) {
            let suffix = Array(currentTarget.dropFirst(oldPath.count))
            storedTargetTask = TaskPath.format(renamed + suffix)
        }
    }

    private func collapseKey(project: String, task: TaskGroup) -> String {
        "\(project.lowercased())\u{1F}\(task.id.lowercased())"
    }

    private var collapsedTaskKeys: Set<String> {
        Set(storedCollapsedTasks.split(separator: "\n").map(String.init))
    }

    private func isTaskCollapsed(project: String, task: TaskGroup) -> Bool {
        collapsedTaskKeys.contains(collapseKey(project: project, task: task))
    }

    private func toggleTaskCollapsed(project: String, task: TaskGroup) {
        var keys = collapsedTaskKeys
        let key = collapseKey(project: project, task: task)
        if keys.contains(key) {
            keys.remove(key)
        } else {
            keys.insert(key)
        }
        storedCollapsedTasks = keys.sorted().joined(separator: "\n")
    }
}
