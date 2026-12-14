import SwiftUI
import LestCore

struct ProjectHeader: View {
    let group: ProjectGroup
    let onRename: (_ newName: String) -> Void
    let onNewTask: () -> Void

    @State private var isRenaming = false
    @State private var draftName = ""

    var body: some View {
        HStack(spacing: Theme.itemSpacing) {
            ProjectTile(name: isRenaming && !draftName.trimmingCharacters(in: .whitespaces).isEmpty ? draftName : group.name)
            if isRenaming {
                InlineRenameField(
                    placeholder: "Project name",
                    font: .headline,
                    text: $draftName,
                    canCommit: !draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    onCommit: commitRename,
                    onCancel: cancelRename
                )
            } else {
                Text(group.name)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(group.open.count, format: .number)
                    .font(.subheadline)
                    .bold()
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Theme.rowPadding)
                    .padding(.vertical, Theme.textSpacing)
                    .background(.quaternary, in: .capsule)
                    .accessibilityLabel(openNotesLabel(group.open.count))
            }
        }
        .padding(Theme.rowPadding)
        .accessibilityElement(children: isRenaming ? .contain : .combine)
        .accessibilityAddTraits(.isHeader)
        .contextMenu {
            Button("Rename…", action: startRenaming)
            Button("New Task…", action: onNewTask)
            Divider()
            Button("Open Folder in Finder", action: openFolder)
                .disabled(group.path.flatMap(ProjectFolder.revealable) == nil)
        }
    }

    private func startRenaming() {
        draftName = group.name
        isRenaming = true
    }

    private func commitRename() {
        let value = draftName
        isRenaming = false
        onRename(value)
    }

    private func cancelRename() {
        isRenaming = false
    }

    private func openFolder() {
        guard let path = group.path else { return }
        ProjectFolder.reveal(path)
    }
}
