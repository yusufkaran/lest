import AppKit
import SwiftUI
import Testing
@testable import Lest
import LestCore

/// Where the images go. The suite is skipped unless this is set, so `swift test` stays quick.
private let snapshotDirectory = ProcessInfo.processInfo.environment["LEST_SNAPSHOT_DIR"]

/// Draws the menu bar panel off screen with sample notes and saves it as PNG files.
///
/// The panel only opens from a click on the menu bar, which a script cannot do without
/// accessibility permission, so this is the way to look at a layout change:
/// `make snapshot`, then open the images in `build/snapshots`.
@MainActor
@Suite(.enabled(if: snapshotDirectory != nil))
struct PanelSnapshotTests {
    @Test func lightPanel() throws {
        try snapshot(named: "panel-light", appearance: .aqua, notes: Self.sampleNotes)
    }

    @Test func darkPanel() throws {
        try snapshot(named: "panel-dark", appearance: .darkAqua, notes: Self.sampleNotes)
    }

    @Test func completedPage() throws {
        try snapshot(named: "panel-completed", appearance: .aqua, notes: Self.sampleNotes, showsCompleted: true)
    }

    @Test func darkCompletedPage() throws {
        try snapshot(named: "panel-completed-dark", appearance: .darkAqua, notes: Self.sampleNotes, showsCompleted: true)
    }

    @Test func emptyCompletedPage() throws {
        try snapshot(named: "panel-completed-empty", appearance: .aqua, notes: [], showsCompleted: true)
    }

    @Test func emptyPanel() throws {
        try snapshot(named: "panel-empty", appearance: .aqua, notes: [])
    }

    @Test func nestedTasksLight() throws {
        try snapshot(named: "panel-tasks-light", appearance: .aqua, notes: Self.nestedSampleNotes)
    }

    @Test func nestedTasksDark() throws {
        try snapshot(named: "panel-tasks-dark", appearance: .darkAqua, notes: Self.nestedSampleNotes)
    }

    @Test func singleProjectWithTasksLight() throws {
        let onlyAtlas = Self.nestedSampleNotes.filter { $0.project == "Atlas" }
        try snapshot(named: "panel-single-project-tasks-light", appearance: .aqua, notes: onlyAtlas)
    }

    @Test func singleProjectWithTasksDark() throws {
        let onlyAtlas = Self.nestedSampleNotes.filter { $0.project == "Atlas" }
        try snapshot(named: "panel-single-project-tasks-dark", appearance: .darkAqua, notes: onlyAtlas)
    }

    @Test func nestedCompletedLight() throws {
        try snapshot(named: "panel-tasks-completed-light", appearance: .aqua, notes: Self.nestedSampleNotes, showsCompleted: true)
    }

    private func snapshot(
        named name: String,
        appearance: NSAppearance.Name,
        notes: [Note],
        showsCompleted: Bool = false
    ) throws {
        let directory = try #require(snapshotDirectory)
        let storeDirectory = URL.temporaryDirectory.appending(path: "lest-snapshot-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: storeDirectory) }
        let store = NoteStore(directory: storeDirectory)
        try store.update { $0 = notes }

        // The real panel blurs whatever is behind its window, which an off-screen drawing cannot
        // show, so a plain window color stands in for the frosted backdrop.
        let shape = RoundedRectangle(cornerRadius: Theme.panelRadius, style: .circular)
        let presentation = PanelPresentation()
        presentation.showsCompleted = showsCompleted
        let panel = NotesPanel(model: AppModel(store: store), loginItem: LoginItem(), presentation: presentation)
            .background(Color(nsColor: .windowBackgroundColor), in: shape)
            .overlay { shape.strokeBorder(.separator) }
        let hostingView = NSHostingView(rootView: panel)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: hostingView.fittingSize),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: appearance)
        window.contentView = hostingView
        hostingView.layoutSubtreeIfNeeded()

        let bitmap = try #require(hostingView.bitmapImageRepForCachingDisplay(in: hostingView.bounds))
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
        let png = try #require(bitmap.representation(using: .png, properties: [:]))
        let output = URL(filePath: directory, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try png.write(to: output.appending(path: "\(name).png"))
    }

    private static var sampleNotes: [Note] {
        let hour: TimeInterval = 3600
        return [
            Note(
                text: "Send the invoices to the accountant",
                project: Note.defaultProject,
                createdAt: .now.addingTimeInterval(-9 * 24 * hour)
            ),
            Note(
                text: "Replace the old email address in the footer",
                project: "landing-page",
                path: "/tmp/landing-page",
                createdAt: .now.addingTimeInterval(-3 * 24 * hour)
            ),
            Note(
                text: "Measure the Lighthouse score",
                project: "landing-page",
                createdAt: .now.addingTimeInterval(-4 * 24 * hour),
                doneAt: .now
            ),
            Note(
                text: "Rename the staging bucket",
                project: "Atlas",
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-5 * 24 * hour),
                doneAt: .now.addingTimeInterval(-26 * hour)
            ),
            Note(
                text: "Write the changelog for 2.1",
                project: Note.defaultProject,
                createdAt: .now.addingTimeInterval(-2 * 24 * hour),
                doneAt: .now.addingTimeInterval(-2 * hour)
            ),
            Note(
                text: "Verify the Stripe webhook signature; unsigned requests are accepted for now",
                project: "Atlas",
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-26 * hour)
            ),
            Note(
                text: "Add a retry for rate limits in the import worker",
                project: "Atlas",
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-20 * 60)
            ),
        ]
    }

    private static var nestedSampleNotes: [Note] {
        let hour: TimeInterval = 3600
        return [
            Note(
                text: "Rotate the staging API keys before release",
                project: "Atlas",
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-4 * 24 * hour)
            ),
            Note(
                text: "Show the remaining seat quota on the setup screen",
                project: "Atlas",
                task: ["Plan limits"],
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-3 * 24 * hour)
            ),
            Note(
                text: "Polish the welcome email PDF attachment",
                project: "Atlas",
                task: ["Onboarding"],
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-26 * hour)
            ),
            Note(
                text: "Warn users when write permissions are missing",
                project: "Atlas",
                task: ["Onboarding"],
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-12 * hour)
            ),
            Note(
                text: "Verify Stripe webhook signatures on trial upgrades",
                project: "Atlas",
                task: ["Onboarding", "Billing"],
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-3 * hour)
            ),
            Note(
                text: "Add retry backoff for failed invoice sync jobs",
                project: "Atlas",
                task: ["Onboarding", "Billing"],
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-40 * 60)
            ),
            Note(
                text: "Replace the old email address in the footer",
                project: "landing-page",
                path: "/tmp/landing-page",
                createdAt: .now.addingTimeInterval(-2 * 24 * hour)
            ),
            Note(
                text: "Disable the publish button without write scope",
                project: "Atlas",
                task: ["Onboarding", "Billing"],
                path: "/tmp/Atlas",
                createdAt: .now.addingTimeInterval(-5 * 24 * hour),
                doneAt: .now.addingTimeInterval(-2 * hour)
            ),
        ]
    }
}
