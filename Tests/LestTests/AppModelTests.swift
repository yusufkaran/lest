import Foundation
import Testing
@testable import Lest
import LestCore

@MainActor
final class AppModelTests {
    private let directory = URL.temporaryDirectory.appending(path: "lest-model-\(UUID().uuidString)")
    private let store: NoteStore
    private let model: AppModel

    init() {
        store = NoteStore(directory: directory)
        model = AppModel(store: store)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    @Test func addedNoteIsShownAndSaved() throws {
        model.add("  README yaz  ", to: "Alfa")

        #expect(model.groups.map(\.name) == ["Alfa"])
        #expect(model.openCount == 1)
        #expect(try store.load().map(\.text) == ["README yaz"])
    }

    @Test func noteWithoutProjectGoesToTheGeneralProject() {
        model.add("Fatura gönder", to: "  ")

        #expect(model.projectNames == [Note.defaultProject])
    }

    @Test func blankNoteIsIgnored() throws {
        model.add("   ", to: "Alfa")

        #expect(try store.load().isEmpty)
    }

    @Test func newNoteInheritsTheFolderOfItsProject() throws {
        try store.update { $0.append(Note(text: "ilk", project: "Alfa", path: "/tmp/Alfa")) }
        let model = AppModel(store: store)

        model.add("ikinci", to: "Alfa")

        #expect(try store.load().last?.path == "/tmp/Alfa")
    }

    @Test func toggleCompletesAndReopens() throws {
        model.add("README yaz", to: "Alfa")
        let note = try #require(model.groups.first?.open.first)

        model.toggle(note)
        #expect(model.openCount == 0)
        #expect(model.doneCount == 1)

        model.toggle(note)
        #expect(model.openCount == 1)
        #expect(model.doneCount == 0)
    }

    @Test func deleteRemovesOnlyThatNote() throws {
        model.add("bir", to: "Alfa")
        model.add("iki", to: "Alfa")
        let newest = try #require(model.groups.first?.open.first)

        model.delete(newest)

        #expect(try store.load().map(\.text) == ["bir"])
    }

    @Test func clearDoneKeepsOpenNotes() throws {
        model.add("bir", to: "Alfa")
        model.add("iki", to: "Alfa")
        model.toggle(try #require(model.groups.first?.open.first))

        model.clearDone()

        #expect(try store.load().map(\.text) == ["bir"])
        #expect(model.doneCount == 0)
    }

    /// This is the path a note takes when Claude adds it with the `lest` command.
    @Test func noteWrittenByAnotherProcessShowsUp() async throws {
        try store.update { $0.append(Note(text: "dışarıdan eklendi", project: "Alfa")) }

        let deadline = ContinuousClock.now + .seconds(5)
        while model.openCount == 0, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(model.groups.first?.open.map(\.text) == ["dışarıdan eklendi"])
    }

    @Test func unreadableFileIsReportedInsteadOfShowingAnEmptyList() throws {
        try store.createDirectoryIfNeeded()
        try Data("bozuk".utf8).write(to: store.fileURL)

        let model = AppModel(store: store)

        #expect(model.errorMessage != nil)
    }

    @Test func addMoveRenameAndUngroupTasks() throws {
        model.add("Fatura PDF", to: "Atlas", task: ["Ödeme akışı"])
        model.add("İmza testi", to: "atlas", task: ["ödeme akışı", "Webhook"])
        model.add("Genel not", to: "Atlas")

        let group = try #require(model.groups.first)
        #expect(group.name == "Atlas")
        #expect(group.taskPaths == [["Ödeme akışı"], ["Ödeme akışı", "Webhook"]])

        // Move general note into existing sub-breakdown
        let general = try #require(group.directOpen.first)
        model.move(general, toTask: ["ödeme akışı", "webhook"])
        #expect(try store.load().first { $0.id == general.id }?.task == ["Ödeme akışı", "Webhook"])

        // Rename parent task updates both direct and nested notes
        model.renameTask(["Ödeme akışı"], to: "Billing Flow", in: "Atlas")
        let afterRename = try store.load()
        #expect(afterRename.allSatisfy { $0.task.first == "Billing Flow" })
        #expect(afterRename.filter { $0.task == ["Billing Flow", "Webhook"] }.count == 2)

        // Ungrouping sub-breakdown moves its notes up into parent task
        model.ungroupTask(["Billing Flow", "Webhook"], in: "Atlas")
        #expect(try store.load().allSatisfy { $0.task == ["Billing Flow"] })

        // Ungrouping top-level task moves its notes to project root
        model.ungroupTask(["Billing Flow"], in: "Atlas")
        #expect(try store.load().allSatisfy { $0.task.isEmpty })
    }

    @Test func editNoteMoveProjectAndRenameProject() throws {
        model.add("İlk metin", to: "atlas", task: ["Ödeme akışı"])
        model.add("İkinci", to: "Landing")
        let note = try #require(model.groups.first { $0.name == "atlas" }?.open.first)

        model.edit(note, text: "  Güncel metin  ")
        #expect(try store.load().first { $0.id == note.id }?.text == "Güncel metin")

        // Casing-only project rename should apply cleanly
        let renamed = model.renameProject("atlas", to: "Atlas")
        #expect(renamed == "Atlas")
        #expect(model.projectNames.contains("Atlas"))
        #expect(!model.projectNames.contains("atlas"))

        // Moving a note to another project preserves its task
        let movedNote = try #require(model.groups.first { $0.name == "Atlas" }?.open.first)
        model.move(movedNote, toProject: "Landing")
        let saved = try #require(try store.load().first { $0.id == movedNote.id })
        #expect(saved.project == "Landing")
        #expect(saved.task == ["Ödeme akışı"])
    }
}
