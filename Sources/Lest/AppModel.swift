import Foundation
import Observation
import LestCore

/// The notes shown in the menu bar panel, kept in step with the shared notes file.
@MainActor @Observable
final class AppModel {
    private(set) var groups: [ProjectGroup] = []
    private(set) var errorMessage: String?

    @ObservationIgnored private let store: NoteStore

    var openCount: Int { groups.reduce(0) { $0 + $1.open.count } }
    var doneCount: Int { groups.reduce(0) { $0 + $1.done.count } }
    var projectNames: [String] { groups.map(\.name) }
    var completedDays: [CompletedDay] { CompletedDay.grouping(groups.flatMap(\.done)) }

    init(store: NoteStore = .standard) {
        self.store = store
        reload()
        watchForChanges()
    }

    func taskPaths(for project: String) -> [[String]] {
        groups.first { $0.name.caseInsensitiveCompare(project) == .orderedSame }?.taskPaths ?? []
    }

    func add(_ text: String, to project: String, task: [String] = []) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        change { notes in
            let resolvedProject = TaskPath.canonicalizeProject(project, existing: notes)
            let resolvedTask = TaskPath.canonicalize(task, inProject: resolvedProject, existing: notes)
            let path = notes.last { $0.project == resolvedProject && $0.path != nil }?.path
            notes.append(Note(text: text, project: resolvedProject, task: resolvedTask, path: path))
        }
    }

    func edit(_ note: Note, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != note.text else { return }

        change { notes in
            guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
            notes[index].text = trimmed
        }
    }

    func move(_ note: Note, toProject project: String) {
        let trimmed = project.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        change { notes in
            guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
            let resolvedProject = TaskPath.canonicalizeProject(trimmed, existing: notes)
            guard notes[index].project != resolvedProject else { return }
            notes[index].project = resolvedProject
            notes[index].path = notes.last { $0.project == resolvedProject && $0.path != nil }?.path
            if !notes[index].task.isEmpty {
                notes[index].task = TaskPath.canonicalize(notes[index].task, inProject: resolvedProject, existing: notes)
            }
        }
    }

    func move(_ note: Note, toTask task: [String]) {
        change { notes in
            guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
            let resolvedTask = TaskPath.canonicalize(task, inProject: notes[index].project, existing: notes)
            notes[index].task = resolvedTask
        }
    }

    @discardableResult
    func renameProject(_ oldName: String, to newName: String) -> String? {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var finalName: String?
        change { notes in
            let others = notes.filter { !TaskPath.sameSegment($0.project, oldName) }
            let resolved = others.last { TaskPath.sameSegment($0.project, trimmed) }?.project ?? trimmed
            guard resolved != oldName else { return }

            let mergedPath = others.last { $0.project == resolved && $0.path != nil }?.path
            for index in notes.indices where TaskPath.sameSegment(notes[index].project, oldName) {
                notes[index].project = resolved
                if let mergedPath, notes[index].path == nil {
                    notes[index].path = mergedPath
                }
            }
            finalName = resolved
        }
        return finalName
    }

    @discardableResult
    func renameTask(_ oldPath: [String], to newName: String, in project: String) -> [String]? {
        let replacement = TaskPath.parse(newName)
        guard !oldPath.isEmpty, !replacement.isEmpty else { return nil }
        let newPrefix = Array(oldPath.dropLast()) + replacement
        guard oldPath != newPrefix else { return nil }

        change { notes in
            for index in notes.indices {
                guard TaskPath.sameSegment(notes[index].project, project),
                      TaskPath.matches(notes[index].task, prefix: oldPath)
                else { continue }
                let suffix = Array(notes[index].task.dropFirst(oldPath.count))
                notes[index].task = newPrefix + suffix
            }
        }
        return newPrefix
    }

    func ungroupTask(_ taskPath: [String], in project: String) {
        guard !taskPath.isEmpty else { return }
        let parent = Array(taskPath.dropLast())

        change { notes in
            for index in notes.indices {
                guard TaskPath.sameSegment(notes[index].project, project),
                      TaskPath.matches(notes[index].task, prefix: taskPath)
                else { continue }
                let suffix = Array(notes[index].task.dropFirst(taskPath.count))
                notes[index].task = TaskPath.canonicalize(parent + suffix, inProject: project, existing: notes)
            }
        }
    }

    func toggle(_ note: Note) {
        change { notes in
            guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
            notes[index].doneAt = notes[index].isDone ? nil : .now
        }
    }

    func delete(_ note: Note) {
        change { $0.removeAll { $0.id == note.id } }
    }

    func clearDone() {
        change { $0.removeAll(where: \.isDone) }
    }

    private func change(_ body: (inout [Note]) -> Void) {
        do {
            let notes = try store.update { notes in
                body(&notes)
                return notes
            }
            show(notes)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reload() {
        do {
            show(try store.load())
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func show(_ notes: [Note]) {
        let groups = ProjectGroup.grouping(notes)
        if groups != self.groups { self.groups = groups }
        errorMessage = nil
    }

    /// Claude adds notes by running `lest`, which rewrites the notes file behind the app's back.
    private func watchForChanges() {
        do {
            try store.createDirectoryIfNeeded()
        } catch {
            errorMessage = error.localizedDescription
            return
        }

        let changes = DirectoryWatcher.changes(in: store.directory)
        Task { [weak self] in
            for await _ in changes {
                self?.reload()
            }
        }
    }
}
