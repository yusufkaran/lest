import Foundation

/// A task breakdown inside a project, with notes filed directly under it and any nested
/// sub-breakdowns below it.
public struct TaskGroup: Identifiable, Equatable, Sendable {
    /// Display name of this level, e.g. `"Onboarding"` or `"Billing"`.
    public var name: String
    /// Full path from the project root, e.g. `["Onboarding", "Billing"]`.
    public var path: [String]
    /// Open notes filed directly at this level, newest first.
    public var open: [Note] = []
    /// Completed notes filed directly at this level, newest first.
    public var done: [Note] = []
    /// Nested sub-breakdowns, ordered with most recently active open sub-breakdown first.
    public var children: [TaskGroup] = []

    public var id: String { path.joined(separator: "\u{1F}") }

    /// Total open notes in this breakdown and all nested sub-breakdowns.
    public var openCount: Int {
        open.count + children.reduce(0) { $0 + $1.openCount }
    }

    /// Total completed notes in this breakdown and all nested sub-breakdowns.
    public var doneCount: Int {
        done.count + children.reduce(0) { $0 + $1.doneCount }
    }

    /// All open notes in this breakdown subtree, direct notes followed by sub-breakdowns.
    public var allOpen: [Note] {
        open + children.flatMap(\.allOpen)
    }

    /// All completed notes in this breakdown subtree, direct notes followed by sub-breakdowns.
    public var allDone: [Note] {
        done + children.flatMap(\.allDone)
    }

    /// Every breakdown path in this subtree, depth-first.
    public var allPaths: [[String]] {
        [path] + children.flatMap(\.allPaths)
    }

    /// A copy containing only open notes and sub-breakdowns that still have open notes.
    public var openOnly: TaskGroup? {
        let openChildren = children.compactMap(\.openOnly)
        guard !open.isEmpty || !openChildren.isEmpty else { return nil }
        return TaskGroup(name: name, path: path, open: open, done: [], children: openChildren)
    }

    public init(
        name: String,
        path: [String],
        open: [Note] = [],
        done: [Note] = [],
        children: [TaskGroup] = []
    ) {
        self.name = name
        self.path = path
        self.open = open
        self.done = done
        self.children = children
    }

    /// Builds a tree of task breakdowns from notes already ordered newest-first.
    static func buildTree(from newestFirst: [Note], parentPath: [String] = []) -> [TaskGroup] {
        let depth = parentPath.count
        var buckets: [(name: String, notes: [Note])] = []
        var openOrder: [Int] = []
        var hasOpen: Set<Int> = []

        for note in newestFirst where note.task.count > depth {
            let segment = note.task[depth]
            let index: Int
            if let existing = buckets.firstIndex(where: { TaskPath.sameSegment($0.name, segment) }) {
                buckets[existing].notes.append(note)
                index = existing
            } else {
                index = buckets.count
                buckets.append((name: segment, notes: [note]))
            }
            if !note.isDone && hasOpen.insert(index).inserted {
                openOrder.append(index)
            }
        }

        // Breakdowns with the most recently added open note come first; finished-only
        // breakdowns follow alphabetically.
        let finishedOrder = buckets.indices
            .filter { !hasOpen.contains($0) }
            .sorted {
                buckets[$0].name.localizedCaseInsensitiveCompare(buckets[$1].name) == .orderedAscending
            }

        return (openOrder + finishedOrder).map { index in
            let bucket = buckets[index]
            let path = parentPath + [bucket.name]
            var directOpen: [Note] = []
            var directDone: [Note] = []
            var deeper: [Note] = []

            for note in bucket.notes {
                if note.task.count == depth + 1 {
                    if note.isDone {
                        directDone.append(note)
                    } else {
                        directOpen.append(note)
                    }
                } else {
                    deeper.append(note)
                }
            }

            let children = buildTree(from: deeper, parentPath: path)
            return TaskGroup(
                name: bucket.name,
                path: path,
                open: directOpen,
                done: directDone,
                children: children
            )
        }
    }
}
