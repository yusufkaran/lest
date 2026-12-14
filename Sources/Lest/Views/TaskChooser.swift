import SwiftUI
import LestCore

enum TaskMenuFormatting {
    /// Indents nested sub-breakdowns in menus so their hierarchy reads clearly.
    static func menuTitle(for path: [String]) -> String {
        guard let leaf = path.last else { return "" }
        let depth = path.count - 1
        guard depth > 0 else { return leaf }
        return String(repeating: "  ", count: depth) + "↳ " + leaf
    }
}

/// Picks the optional task (or nested sub-breakdown) a hand-written note goes to, or names a new one.
struct TaskChooser: View {
    let tasks: [[String]]
    let projectColor: Color
    @Binding var task: [String]
    var focus: FocusState<AddNoteField?>.Binding
    let intent: AddNoteIntent?

    @State private var isNaming = false
    @State private var namingParent: [String] = []
    @State private var newName = ""
    @State private var cancelledNaming = false

    /// Known task paths in the current project, plus the selected one if it has no notes yet.
    private var choices: [[String]] {
        var paths = tasks
        if !task.isEmpty, !paths.contains(where: { TaskPath.equals($0, task) }) {
            paths.append(task)
        }
        return paths
    }

    private var canonicalSelection: Binding<[String]> {
        Binding(
            get: {
                guard !task.isEmpty else { return [] }
                return choices.first { TaskPath.equals($0, task) } ?? task
            },
            set: { task = $0 }
        )
    }

    var body: some View {
        Group {
            if isNaming {
                namingField
            } else {
                pickerControl
            }
        }
        .onChange(of: intent) { handleIntent() }
    }

    private var namingField: some View {
        HStack(spacing: 4) {
            if !namingParent.isEmpty {
                Text("\(TaskPath.format(namingParent)) /")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
                    .layoutPriority(0)
            }
            TextField(
                namingParent.isEmpty ? "Task or Task / Sub…" : "Sub-task name",
                text: $newName
            )
            .textFieldStyle(.plain)
            .frame(minWidth: 96, maxWidth: Theme.taskFieldMaxWidth)
            .focused(focus, equals: .taskName)
            .onSubmit(finishNaming)
            .onExitCommand(perform: cancelNaming)
        }
        .font(.callout)
        .padding(.horizontal, Theme.itemSpacing)
        .padding(.vertical, Theme.chipSpacing)
        .background(.quaternary, in: .capsule)
        .onAppear(perform: focusName)
        .onChange(of: focus.wrappedValue) { useNameWhenFocusLeaves() }
    }

    private var pickerControl: some View {
        HStack(spacing: 0) {
            Menu {
                Picker("Task", selection: canonicalSelection) {
                    Text("No Task").tag([String]())
                    if !choices.isEmpty {
                        Divider()
                        ForEach(choices, id: \.self) { path in
                            Text(TaskMenuFormatting.menuTitle(for: path)).tag(path)
                        }
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Divider()
                Button("New Task…", action: startNewTask)
                if let currentLeaf = task.last {
                    Button("New Sub-task in \"\(currentLeaf)\"…") {
                        startNewSubtask(under: task)
                    }
                }
            } label: {
                HStack(spacing: Theme.chipSpacing) {
                    if !task.isEmpty {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(projectColor)
                            .frame(width: Theme.accentBarWidth, height: 10)
                    }
                    Text(task.isEmpty ? "Task" : TaskPath.format(task))
                        .lineLimit(1)
                        .truncationMode(.head)
                        .foregroundStyle(task.isEmpty ? .secondary : .primary)
                    PhosphorIcon(.caretDownBold, size: Theme.dotSize + 2)
                        .foregroundStyle(.secondary)
                }
                .font(.callout)
                .padding(.leading, Theme.itemSpacing)
                .padding(.trailing, task.isEmpty ? Theme.itemSpacing : Theme.chipSpacing)
                .padding(.vertical, Theme.chipSpacing)
                .frame(maxWidth: Theme.taskFieldMaxWidth)
                .contentShape(.capsule)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(task.isEmpty ? "No task breakdown" : "Task: \(TaskPath.format(task))")

            if !task.isEmpty {
                Button(action: clearTask) {
                    PhosphorIcon(.plusBold, size: 8.5)
                        .rotationEffect(.degrees(45))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 4)
                .help("Clear task")
                .accessibilityLabel("Clear task")
            }
        }
        .background(
            task.isEmpty ? AnyShapeStyle(.quaternary.opacity(0.65)) : AnyShapeStyle(projectColor.opacity(0.15)),
            in: .capsule
        )
    }

    private func handleIntent() {
        guard let intent else { return }
        switch intent.action {
        case .focusNote:
            if isNaming {
                cancelledNaming = true
                isNaming = false
            }
        case .startNewTask:
            startNewTask()
        case .startNewSubtask(let parent):
            startNewSubtask(under: parent)
        }
    }

    private func startNewTask() {
        namingParent = []
        newName = ""
        cancelledNaming = false
        isNaming = true
        focus.wrappedValue = .taskName
    }

    private func startNewSubtask(under parent: [String]) {
        namingParent = parent
        newName = ""
        cancelledNaming = false
        isNaming = true
        focus.wrappedValue = .taskName
    }

    private func clearTask() {
        task = []
        focus.wrappedValue = .note
    }

    private func focusName() {
        focus.wrappedValue = .taskName
    }

    private func finishNaming() {
        applyName()
        focus.wrappedValue = .note
    }

    private func cancelNaming() {
        cancelledNaming = true
        newName = ""
        isNaming = false
        focus.wrappedValue = .note
    }

    private func useNameWhenFocusLeaves() {
        if focus.wrappedValue != .taskName {
            if cancelledNaming {
                cancelledNaming = false
            } else {
                applyName()
            }
        }
    }

    private func applyName() {
        let parsed = TaskPath.parse(newName)
        if !parsed.isEmpty {
            task = namingParent + parsed
        }
        isNaming = false
    }
}
