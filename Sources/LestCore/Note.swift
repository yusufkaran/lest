import Foundation

/// One thing to remember, tied to the project (and optionally a task breakdown) it was written for.
public struct Note: Codable, Identifiable, Equatable, Sendable {
    /// Project used when a note is not written from inside any project folder.
    public static let defaultProject = "General"

    public var id: String
    public var text: String
    public var project: String
    /// Optional breakdown path inside the project, e.g. `["Onboarding"]` or
    /// `["Onboarding", "Billing"]`. Empty when the note sits directly under the project.
    public var task: [String]
    /// Root folder of the project, known when the note was added from inside it.
    public var path: String?
    public var createdAt: Date
    public var doneAt: Date?

    public var isDone: Bool { doneAt != nil }

    /// Prefix shown in the command line; long enough to stay unique in a personal list.
    public var shortID: String { String(id.prefix(8)) }

    /// Project and optional task breakdown combined for display, e.g. `"Atlas / Onboarding"`.
    public var locationLabel: String {
        task.isEmpty ? project : "\(project)\(TaskPath.separator)\(TaskPath.format(task))"
    }

    public init(
        id: String = UUID().uuidString.lowercased(),
        text: String,
        project: String,
        task: [String] = [],
        path: String? = nil,
        createdAt: Date = .now,
        doneAt: Date? = nil
    ) {
        self.id = id
        self.text = text
        self.project = project
        self.task = TaskPath.normalize(task)
        self.path = path
        self.createdAt = createdAt
        self.doneAt = doneAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, text, project, task, path, createdAt, doneAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        text = try container.decode(String.self, forKey: .text)
        project = try container.decode(String.self, forKey: .project)
        path = try container.decodeIfPresent(String.self, forKey: .path)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        doneAt = try container.decodeIfPresent(Date.self, forKey: .doneAt)

        if let segments = try? container.decodeIfPresent([String].self, forKey: .task) {
            task = TaskPath.normalize(segments)
        } else if let raw = try? container.decodeIfPresent(String.self, forKey: .task) {
            task = TaskPath.parse(raw)
        } else {
            task = []
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(text, forKey: .text)
        try container.encode(project, forKey: .project)
        if !task.isEmpty {
            try container.encode(task, forKey: .task)
        }
        try container.encodeIfPresent(path, forKey: .path)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(doneAt, forKey: .doneAt)
    }
}
