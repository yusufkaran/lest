import SwiftUI
import LestCore

/// Which task breakdown to focus on within a single project.
enum TaskFilter: Equatable {
    case all
    case task(String)
    case ungrouped
}

/// Secondary chips that narrow a project to one top-level task breakdown (with its sub-breakdowns)
/// or to its ungrouped project notes.
struct TaskFilterBar: View {
    let group: ProjectGroup
    @Binding var filter: TaskFilter

    private var projectColor: Color { Theme.color(forProject: group.name) }

    var body: some View {
        FlowLayout(spacing: Theme.chipSpacing) {
            TaskFilterChip(
                title: "All",
                count: group.open.count,
                accent: projectColor,
                value: .all,
                selection: $filter
            )
            ForEach(group.openTasks) { task in
                TaskFilterChip(
                    title: task.name,
                    count: task.openCount,
                    accent: projectColor,
                    value: .task(task.name),
                    selection: $filter
                )
            }
            if !group.directOpen.isEmpty {
                TaskFilterChip(
                    title: "Other",
                    count: group.directOpen.count,
                    accent: projectColor,
                    value: .ungrouped,
                    selection: $filter
                )
            }
        }
        .padding(.horizontal, Theme.padding)
    }
}

private struct TaskFilterChip: View {
    let title: String
    let count: Int
    let accent: Color
    let value: TaskFilter
    @Binding var selection: TaskFilter

    private var isSelected: Bool { selection == value }

    var body: some View {
        Button(action: select) {
            HStack(spacing: Theme.chipSpacing) {
                Text(title)
                    .lineLimit(1)
                Text(count, format: .number)
                    .monospacedDigit()
                    .opacity(isSelected ? 0.8 : 0.55)
            }
            .font(.subheadline)
            .fontWeight(isSelected ? .semibold : .regular)
            .padding(.horizontal, Theme.itemSpacing)
            .padding(.vertical, 4.5)
            .frame(maxWidth: Theme.chipMaxWidth)
            .foregroundStyle(isSelected ? AnyShapeStyle(accent) : AnyShapeStyle(.secondary))
            .background(
                isSelected ? AnyShapeStyle(accent.opacity(0.16)) : AnyShapeStyle(.quaternary.opacity(0.65)),
                in: .capsule
            )
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("\(title), \(openNotesLabel(count))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func select() {
        selection = value
    }
}
