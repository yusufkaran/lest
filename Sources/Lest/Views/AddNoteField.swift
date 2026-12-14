import Foundation

/// The text fields of the add bar, for moving keyboard focus between them.
enum AddNoteField {
    case note
    case projectName
    case taskName
}

/// One-shot focus/naming request sent from the list (e.g. clicking "+" or "Add Sub-task…")
/// down into the add bar.
struct AddNoteIntent: Equatable {
    enum Action: Equatable {
        case focusNote
        case startNewTask
        case startNewSubtask(parent: [String])
    }

    var id = UUID()
    var action: Action
}
