import Foundation

/// Helpers for parsing, formatting and matching hierarchical task paths inside a project,
/// such as `["Onboarding"]` or `["Onboarding", "Billing"]`.
public enum TaskPath {
    public static let separator = " / "
    private static let turkishLocale = Locale(identifier: "tr_TR")

    /// Splits a slash-separated string like `"Onboarding / Billing"` into trimmed segments.
    public static func parse(_ raw: String) -> [String] {
        raw.split(separator: "/")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// Normalizes an array of segments, splitting any embedded slashes and dropping blanks.
    public static func normalize(_ segments: [String]) -> [String] {
        segments.flatMap(parse)
    }

    /// Joins segments for display, e.g. `"Onboarding / Billing"`.
    public static func format(_ segments: [String]) -> String {
        segments.joined(separator: separator)
    }

    /// Compares two names ignoring case, handling both standard (`API`/`api`) and Turkish
    /// (`AKIŞ`/`akış`, `İ`/`i`) casing.
    public static func sameSegment(_ first: String, _ second: String) -> Bool {
        first.caseInsensitiveCompare(second) == .orderedSame
            || first.compare(second, options: .caseInsensitive, locale: turkishLocale) == .orderedSame
    }

    /// Whether `path` starts with `prefix`, compared segment-by-segment ignoring case.
    public static func matches(_ path: [String], prefix: [String]) -> Bool {
        guard path.count >= prefix.count else { return false }
        return zip(path, prefix).allSatisfy(sameSegment)
    }

    /// Whether two task paths refer to the same breakdown, ignoring case.
    public static func equals(_ first: [String], _ second: [String]) -> Bool {
        first.count == second.count && zip(first, second).allSatisfy(sameSegment)
    }

    /// Reuses the spelling of an existing project so `"atlas"` and `"Atlas"` stay one project.
    public static func canonicalizeProject(_ name: String, existing notes: [Note]) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Note.defaultProject }
        let match = notes.last { sameSegment($0.project, trimmed) }
        return match?.project ?? trimmed
    }

    /// Reuses existing spellings of matching task segments within the same project, walking
    /// level by level so `"onboarding / billing"` adopts `["Onboarding", "Billing"]`.
    public static func canonicalize(_ segments: [String], inProject project: String, existing notes: [Note]) -> [String] {
        let normalized = normalize(segments)
        guard !normalized.isEmpty else { return [] }

        let projectNotes = notes.filter { sameSegment($0.project, project) }
        var resolved: [String] = []
        for (depth, segment) in normalized.enumerated() {
            let match = projectNotes.last { note in
                note.task.count > depth
                    && zip(resolved, note.task).allSatisfy(sameSegment)
                    && sameSegment(note.task[depth], segment)
            }
            resolved.append(match?.task[depth] ?? segment)
        }
        return resolved
    }
}
