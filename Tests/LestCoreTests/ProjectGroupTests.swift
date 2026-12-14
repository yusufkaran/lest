import Foundation
import Testing
@testable import LestCore

struct ProjectGroupTests {
    private func note(_ text: String, _ project: String, at seconds: TimeInterval, done: Bool = false) -> Note {
        let created = Date(timeIntervalSince1970: seconds)
        return Note(text: text, project: project, createdAt: created, doneAt: done ? created : nil)
    }

    @Test func projectWithNewestOpenNoteComesFirst() {
        let groups = ProjectGroup.grouping([
            note("eski", "Alfa", at: 100),
            note("yeni", "Beta", at: 300),
            note("bitmiş ama en yeni", "Alfa", at: 900, done: true),
        ])

        #expect(groups.map(\.name) == ["Beta", "Alfa"])
    }

    @Test func notesAreNewestFirstAndSplitByState() {
        let groups = ProjectGroup.grouping([
            note("bir", "Alfa", at: 100),
            note("iki", "Alfa", at: 200, done: true),
            note("üç", "Alfa", at: 300),
        ])

        #expect(groups.first?.open.map(\.text) == ["üç", "bir"])
        #expect(groups.first?.done.map(\.text) == ["iki"])
    }

    @Test func notesFromTheSameSecondKeepLatestAddedFirst() {
        let groups = ProjectGroup.grouping([
            note("önce eklenen", "Alfa", at: 100),
            note("sonra eklenen", "Alfa", at: 100),
        ])

        #expect(groups.first?.open.map(\.text) == ["sonra eklenen", "önce eklenen"])
    }

    @Test func projectFolderComesFromTheLatestNoteThatKnowsIt() {
        var known = note("klasörlü", "Alfa", at: 100)
        known.path = "/tmp/Alfa"

        let groups = ProjectGroup.grouping([known, note("klasörsüz", "Alfa", at: 200)])

        #expect(groups.first?.path == "/tmp/Alfa")
    }

    @Test func groupsNotesIntoNestedTasksAndSubBreakdowns() throws {
        let notes = [
            Note(text: "genel eski", project: "Atlas", createdAt: Date(timeIntervalSince1970: 100)),
            Note(text: "pdf düzenle", project: "Atlas", task: ["Ödeme akışı"], createdAt: Date(timeIntervalSince1970: 200)),
            Note(
                text: "imza kontrolü",
                project: "Atlas",
                task: ["Ödeme akışı", "Webhook testi"],
                createdAt: Date(timeIntervalSince1970: 400)
            ),
            Note(
                text: "yeniden deneme ölç",
                project: "Atlas",
                task: ["Ödeme akışı", "Webhook testi"],
                createdAt: Date(timeIntervalSince1970: 500)
            ),
            Note(text: "plan limiti", project: "Atlas", task: ["Limitler"], createdAt: Date(timeIntervalSince1970: 300)),
        ]

        let group = try #require(ProjectGroup.grouping(notes).first)
        #expect(group.open.count == 5)
        #expect(group.directOpen.map(\.text) == ["genel eski"])
        #expect(group.tasksLeadOpenActivity == true)
        #expect(group.tasks.map(\.name) == ["Ödeme akışı", "Limitler"])

        let billing = try #require(group.tasks.first)
        #expect(billing.openCount == 3)
        #expect(billing.open.map(\.text) == ["pdf düzenle"])
        #expect(billing.children.map(\.name) == ["Webhook testi"])
        #expect(billing.children.first?.path == ["Ödeme akışı", "Webhook testi"])
        #expect(billing.children.first?.open.map(\.text) == ["yeniden deneme ölç", "imza kontrolü"])
        #expect(group.taskPaths == [["Ödeme akışı"], ["Ödeme akışı", "Webhook testi"], ["Limitler"]])
    }

    @Test func directNoteNewerThanTasksLeadsOpenActivity() throws {
        let notes = [
            Note(text: "task notu", project: "Atlas", task: ["Ödeme akışı"], createdAt: Date(timeIntervalSince1970: 100)),
            Note(text: "yeni genel not", project: "Atlas", createdAt: Date(timeIntervalSince1970: 200)),
        ]

        let group = try #require(ProjectGroup.grouping(notes).first)
        #expect(group.tasksLeadOpenActivity == false)
    }

    @Test func taskWithNewestOpenNoteComesBeforeTaskWithNewerCompletedNote() throws {
        let notes = [
            Note(text: "eski açık", project: "Atlas", task: ["Eski"], createdAt: Date(timeIntervalSince1970: 100)),
            Note(text: "yeni açık", project: "Atlas", task: ["Aktif"], createdAt: Date(timeIntervalSince1970: 300)),
            Note(
                text: "en yeni ama bitmiş",
                project: "Atlas",
                task: ["Eski"],
                createdAt: Date(timeIntervalSince1970: 900),
                doneAt: Date(timeIntervalSince1970: 950)
            ),
        ]

        let group = try #require(ProjectGroup.grouping(notes).first)
        #expect(group.tasks.map(\.name) == ["Aktif", "Eski"])
    }

    @Test func filteringByTaskPrefixIncludesNestedSubBreakdowns() throws {
        let notes = [
            Note(text: "genel", project: "Atlas", createdAt: Date(timeIntervalSince1970: 100)),
            Note(text: "ana task notu", project: "Atlas", task: ["Ödeme akışı"], createdAt: Date(timeIntervalSince1970: 200)),
            Note(
                text: "alt kırılım notu",
                project: "Atlas",
                task: ["Ödeme akışı", "Webhook testi"],
                createdAt: Date(timeIntervalSince1970: 300)
            ),
            Note(text: "başka task", project: "Atlas", task: ["Limitler"], createdAt: Date(timeIntervalSince1970: 400)),
        ]

        let group = try #require(ProjectGroup.grouping(notes).first)
        let billingOnly = try #require(group.filtering(taskPrefix: ["ödeme akışı"]))
        #expect(billingOnly.open.map(\.text) == ["alt kırılım notu", "ana task notu"])
        #expect(billingOnly.directOpen.isEmpty)

        let subOnly = try #require(group.filtering(taskPrefix: ["ödeme akışı", "webhook testi"]))
        #expect(subOnly.open.map(\.text) == ["alt kırılım notu"])

        let directOnly = try #require(group.directNotesOnly())
        #expect(directOnly.open.map(\.text) == ["genel"])
        #expect(directOnly.tasks.isEmpty)
    }

    @Test func taskPathParsesAndCanonicalizesAcrossLevels() {
        #expect(TaskPath.parse("  Ödeme akışı / Webhook testi / ") == ["Ödeme akışı", "Webhook testi"])
        let existing = [
            Note(text: "a", project: "Atlas", task: ["Ödeme akışı", "Webhook testi"]),
            Note(text: "b", project: "Other", task: ["ödeme akışı", "other"]),
        ]
        #expect(
            TaskPath.canonicalize(["ödeme akışı", "webhook testi", "Yeni"], inProject: "atlas", existing: existing)
                == ["Ödeme akışı", "Webhook testi", "Yeni"]
        )
    }
}
