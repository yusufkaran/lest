import Foundation

/// The notes of one project, split into what is still open and what is done, and optionally
/// organized into nested task breakdowns.
public struct ProjectGroup: Identifiable, Equatable, Sendable {
    public var name: String
    public var path: String?
    /// All open notes in the project, newest first (both direct and inside task breakdowns).
    public var open: [Note] = []
    /// All completed notes in the project, newest first.
    public var done: [Note] = []
    /// Open notes sitting directly under the project (not in any task), newest first.
    public var directOpen: [Note] = []
    /// Completed notes sitting directly under the project, newest first.
    public var directDone: [Note] = []
    /// Top-level task breakdowns in this project, newest open activity first.
    public var tasks: [TaskGroup] = []

    public var id: String { name }

    /// Task breakdowns that still contain at least one open note.
    public var openTasks: [TaskGroup] {
        tasks.compactMap(\.openOnly)
    }

    /// A copy containing only open notes, or `nil` when nothing is open.
    public var openOnly: ProjectGroup? {
        guard !open.isEmpty else { return nil }
        return ProjectGroup(
            name: name,
            path: path,
            open: open,
            done: [],
            directOpen: directOpen,
            directDone: [],
            tasks: openTasks
        )
    }

    /// All known task paths in this project (including from completed notes), depth-first.
    public var taskPaths: [[String]] {
        tasks.flatMap(\.allPaths)
    }

    /// True when the most recently added open note in this project belongs to a task breakdown
    /// rather than sitting directly at the project root.
    public var tasksLeadOpenActivity: Bool {
        open.first.map { !$0.task.isEmpty } ?? false
    }

    /// Returns a filtered project containing only notes whose task starts with `prefix`.
    public func filtering(taskPrefix prefix: [String]) -> ProjectGroup? {
        let filteredOpen = open.filter { TaskPath.matches($0.task, prefix: prefix) }
        let filteredDone = done.filter { TaskPath.matches($0.task, prefix: prefix) }
        guard !filteredOpen.isEmpty || !filteredDone.isEmpty else { return nil }
        return Self.makeGroup(name: name, path: path, open: filteredOpen, done: filteredDone)
    }

    /// Returns a filtered project containing only notes with no task breakdown.
    public func directNotesOnly() -> ProjectGroup? {
        guard !directOpen.isEmpty || !directDone.isEmpty else { return nil }
        return Self.makeGroup(name: name, path: path, open: directOpen, done: directDone)
    }

    /// Groups notes by project. Projects with the most recently added open note come first,
    /// so whatever is being worked on now stays at the top; notes are newest first.
    public static func grouping(_ notes: [Note]) -> [ProjectGroup] {
        // Dates are saved to the second, so position in the file breaks ties between notes
        // added in quick succession.
        let newestFirst = notes.enumerated().sorted { first, second in
            first.element.createdAt == second.element.createdAt
                ? first.offset > second.offset
                : first.element.createdAt > second.element.createdAt
        }

        var buckets: [String: [Note]] = [:]
        var paths: [String: String] = [:]
        var namesWithOpenNotes: [String] = []
        var openNameSet: Set<String> = []

        for (_, note) in newestFirst {
            buckets[note.project, default: []].append(note)
            if paths[note.project] == nil, let path = note.path {
                paths[note.project] = path
            }
            if !note.isDone && openNameSet.insert(note.project).inserted {
                namesWithOpenNotes.append(note.project)
            }
        }

        let finishedNames = buckets.keys.filter { !openNameSet.contains($0) }.sorted()
        return (namesWithOpenNotes + finishedNames).compactMap { name in
            guard let bucket = buckets[name] else { return nil }
            let open = bucket.filter { !$0.isDone }
            let done = bucket.filter(\.isDone)
            return makeGroup(name: name, path: paths[name], open: open, done: done, orderedAll: bucket)
        }
    }

    private static func makeGroup(
        name: String,
        path: String?,
        open: [Note],
        done: [Note],
        orderedAll: [Note]? = nil
    ) -> ProjectGroup {
        let all = orderedAll ?? (open + done)
        return ProjectGroup(
            name: name,
            path: path,
            open: open,
            done: done,
            directOpen: open.filter { $0.task.isEmpty },
            directDone: done.filter { $0.task.isEmpty },
            tasks: TaskGroup.buildTree(from: all.filter { !$0.task.isEmpty })
        )
    }
}
