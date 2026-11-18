import AppKit
@testable import CmuxNextCloudUI
import Testing

/// The Team section draws what is in view: row views alive stay at the visible rows plus one viewport each
/// side at 100 sessions as at 10,000, and a change configures only the rows whose session changed.
@MainActor @Suite struct CloudTeamSectionRenderCountTests {
    typealias Fixture = CloudTeamSessionStoreTests

    /// The most row views a section may hold: its visible rows and one viewport past each edge.
    static let bound = CloudTeamSectionView.maxRows * 3

    static func sessions(_ count: Int, prefix: String = "s") -> [CloudTeamSession] {
        (0..<count).compactMap { CloudTeamSession(Fixture.row("\(prefix)\($0)", at: count - $0)) }
    }

    /// A section laid out at its full height, showing `count` sessions under the Team filter.
    static func section(_ count: Int) async -> (CloudTeamHostingView, CloudTeamSectionView.Shown) {
        let view = await CloudTeamSectionViewTests.section([], CloudTeamSectionViewTests.Recorder())
        let shown = CloudTeamSectionView.Shown(filter: .team, sessions: sessions(count), members: [], placeholder: "")
        view.section.apply(shown)
        view.frame = NSRect(x: 0, y: 0, width: 240,
                            height: CloudTeamSectionView.filterHeight + CloudTeamSectionView.rowHeight * CGFloat(CloudTeamSectionView.maxRows))
        view.layoutSubtreeIfNeeded()
        return (view, shown)
    }

    @Test(arguments: [100, 10_000])
    func rowsAliveStayAtTheViewportAndOverscan(count: Int) async {
        let (view, _) = await Self.section(count)
        let section = view.section
        print("cloud-team-counts n=\(count) rows_alive=\(section.rows.count) views_made=\(section.counts.rowViewsMade)")
        #expect(section.rows.count <= Self.bound)
        #expect(section.counts.rowViewsMade <= Self.bound)
        #expect(section.rows.map(\.titleText) == Array(Self.sessions(count).prefix(section.rows.count).map(\.title)),
                "the made rows are the top ones, in order")
    }

    @Test(arguments: [100, 10_000])
    func oneChangedSessionConfiguresOneRow(count: Int) async {
        var (view, shown) = await Self.section(count)
        let section = view.section
        let before = section.counts
        shown.sessions[3].title = "Renamed"
        section.apply(shown)
        view.layoutSubtreeIfNeeded()
        let configures = section.counts.rowConfigures - before.rowConfigures
        let frames = section.counts.rowFrames - before.rowFrames
        print("cloud-team-counts n=\(count) one_change_configures=\(configures) one_change_frames=\(frames)")
        #expect(configures == 1)
        #expect(frames == 0)
        #expect(section.rows[3].titleText == "Renamed")
    }

    @Test(arguments: [100, 10_000])
    func theSameRowsOrNewMembersConfigureNone(count: Int) async {
        var (view, shown) = await Self.section(count)
        let section = view.section
        let before = section.counts
        section.apply(shown)
        shown.members = [CloudTeamMember(user: "user_c", name: "Cy", role: "member")]
        section.apply(shown)
        view.layoutSubtreeIfNeeded()
        let configures = section.counts.rowConfigures - before.rowConfigures
        print("cloud-team-counts n=\(count) same_rows_and_members_configures=\(configures)")
        #expect(configures == 0)
    }

    @Test(arguments: [100, 10_000])
    func oneScrollStepConfiguresOnlyTheRevealedRow(count: Int) async {
        let (view, _) = await Self.section(count)
        let section = view.section
        let before = section.counts
        section.scroll.contentView.scroll(to: NSPoint(x: 0, y: CloudTeamSectionView.rowHeight))
        section.scroll.reflectScrolledClipView(section.scroll.contentView)
        view.layoutSubtreeIfNeeded()
        let configures = section.counts.rowConfigures - before.rowConfigures
        print("cloud-team-counts n=\(count) scroll_step_configures=\(configures) rows_alive=\(section.rows.count)")
        #expect(configures <= 1)
        #expect(section.rows.count <= Self.bound)
    }

    @Test(arguments: [100, 10_000])
    func anInsertAtTheTopConfiguresTheNewRowOnly(count: Int) async {
        var (view, shown) = await Self.section(count)
        let section = view.section
        let before = section.counts
        let new = Self.sessions(1, prefix: "new")
        shown.sessions.insert(contentsOf: new, at: 0)
        section.apply(shown)
        view.layoutSubtreeIfNeeded()
        let configures = section.counts.rowConfigures - before.rowConfigures
        print("cloud-team-counts n=\(count) top_insert_configures=\(configures)")
        #expect(configures == 1)
        #expect(section.rows.first?.titleText == new.first?.title)
        #expect(section.rows.map(\.titleText) == Array(shown.sessions.prefix(section.rows.count).map(\.title)))
    }

    @Test(arguments: [100, 10_000])
    func aWidthChangeFramesTheMadeRowsOnce(count: Int) async {
        let (view, _) = await Self.section(count)
        let section = view.section
        let before = section.counts
        view.frame.size.width = 300
        view.layoutSubtreeIfNeeded()
        let frames = section.counts.rowFrames - before.rowFrames
        print("cloud-team-counts n=\(count) width_change_frames=\(frames) configures=\(section.counts.rowConfigures - before.rowConfigures)")
        #expect(frames == section.rows.count)
        #expect(section.counts.rowConfigures == before.rowConfigures)
    }
}
