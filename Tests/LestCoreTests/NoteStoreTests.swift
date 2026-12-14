import Foundation
import Testing
@testable import LestCore

struct NoteStoreTests {
    let folder: TemporaryFolder
    let store: NoteStore

    init() throws {
        folder = try TemporaryFolder()
        store = NoteStore(directory: folder.url.appending(path: "store", directoryHint: .isDirectory))
    }

    @Test func loadsNothingBeforeAnythingIsSaved() throws {
        #expect(try store.load().isEmpty)
    }

    @Test func savedNotesComeBackUnchanged() throws {
        let note = Note(
            text: "Rate limit için retry ekle",
            project: "Atlas",
            path: "/tmp/Atlas",
            createdAt: Date(timeIntervalSince1970: 1_800_000_000),
            doneAt: Date(timeIntervalSince1970: 1_800_000_500)
        )
        try store.update { $0.append(note) }

        #expect(try store.load() == [note])
    }

    @Test func unreadableFileIsReportedAndLeftAlone() throws {
        try store.createDirectoryIfNeeded()
        let garbage = Data("not json".utf8)
        try garbage.write(to: store.fileURL)

        #expect(throws: NoteStoreError.self) {
            try store.update { $0.append(Note(text: "x", project: "y")) }
        }
        #expect(try Data(contentsOf: store.fileURL) == garbage)
    }

    @Test func simultaneousWritersDoNotLoseNotes() async throws {
        let store = store
        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<40 {
                group.addTask {
                    try store.update { $0.append(Note(text: "not \(index)", project: "Yük")) }
                }
            }
            try await group.waitForAll()
        }

        #expect(try store.load().count == 40)
    }

    @Test func taskPathRoundTripsAndOmitsEmptyTaskFromJSON() throws {
        let plain = Note(
            text: "Genel not",
            project: "Atlas",
            createdAt: Date(timeIntervalSince1970: 1_800_000_000)
        )
        let nested = Note(
            text: "Webhook imzasını doğrula",
            project: "Atlas",
            task: ["Ödeme akışı", "Fatura testi"],
            createdAt: Date(timeIntervalSince1970: 1_800_000_100)
        )
        try store.update { $0 = [plain, nested] }

        #expect(try store.load() == [plain, nested])
        let json = try String(contentsOf: store.fileURL, encoding: .utf8)
        #expect(json.contains("\"task\""))
        #expect(json.contains("\"Ödeme akışı\""))
        #expect(json.contains("\"Fatura testi\""))

        // Plain note's JSON object should not carry an empty task array.
        let plainStore = NoteStore(directory: folder.url.appending(path: "plain-store", directoryHint: .isDirectory))
        try plainStore.update { $0 = [plain] }
        let plainJSON = try String(contentsOf: plainStore.fileURL, encoding: .utf8)
        #expect(!plainJSON.contains("\"task\""))
    }

    @Test func legacyAndStringTaskFormatsDecodeCleanly() throws {
        try store.createDirectoryIfNeeded()
        let raw = """
            {
              "version": 1,
              "notes": [
                {
                  "id": "11111111-1111-1111-1111-111111111111",
                  "text": "Eski biçim not",
                  "project": "Atlas",
                  "createdAt": "2026-12-10T12:00:00Z"
                },
                {
                  "id": "22222222-2222-2222-2222-222222222222",
                  "text": "Düz string task",
                  "project": "Atlas",
                  "task": "Ödeme akışı / Fatura testi",
                  "createdAt": "2026-12-11T12:00:00Z"
                }
              ]
            }
            """
        try Data(raw.utf8).write(to: store.fileURL)

        let loaded = try store.load()
        #expect(loaded.count == 2)
        #expect(loaded[0].task == [])
        #expect(loaded[1].task == ["Ödeme akışı", "Fatura testi"])
    }
}
