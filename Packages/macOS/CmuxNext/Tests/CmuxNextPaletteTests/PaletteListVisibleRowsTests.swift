import AppKit
@testable import CmuxNextPalette
import CmuxNextTestSupport
import CmuxVisibleRows
import CmuxVisibleRowsTesting
import QuartzCore
import Testing

/// Leo 2026-11-18 (ask-1105ee4cc6): "we draw the visible area, right? Like, that's what we're supposed to do." The
/// palette's result list per keystroke, at 100 and 10,000 results: the visible-rows contract, and the keystrokes
/// typing makes (the same results again, one row dropped, two rows trading places), each configuring only the
/// mounted rows whose content changed and asking no height of a row the table kept. Each case prints its counts
/// ("palette-list-work").
@MainActor @Suite(.serialized, .closesItsWindows, .timeLimit(.minutes(5)))
struct PaletteListVisibleRowsTests {
    @Test func visibleRows() async throws {
        try await VisibleRowsContract.check(PaletteListRows.self)
    }

    static func report(_ name: String, _ n: Int, _ work: ListWorkMeter.Reading) {
        print("palette-list-work n=\(n) \(name): \(work)")
    }

    /// A keystroke whose results draw the same (a new version of the same rows) configures no row and asks no height.
    @Test(arguments: VisibleRowsContract.sizes)
    func sameResultsConfigureNoRow(n: Int) async throws {
        let f = try await PaletteListRows(rows: n)
        defer { f.close() }
        _ = f.list.listWork.take()
        f.show(PaletteListRows.rows(n))
        let work = f.list.listWork.take()
        Self.report("same-results", n, work)
        #expect(work.rowsConfigured == 0)
        #expect(work.rowsLaidOut == 0)
    }

    /// Typing drops the first result: the rows below move up as they are; only the row the move reveals is
    /// configured, and only its height is asked.
    @Test(arguments: VisibleRowsContract.sizes)
    func droppingTheFirstRowConfiguresOnlyTheRevealedRow(n: Int) async throws {
        let f = try await PaletteListRows(rows: n)
        defer { f.close() }
        _ = f.list.listWork.take()
        let rows = Array(PaletteListRows.rows(n).dropFirst())
        f.show(rows)
        let work = f.list.listWork.take()
        Self.report("drop-first", n, work)
        #expect(work.rowsConfigured <= 2)
        #expect(work.rowsLaidOut <= 2)
        f.expectMountedRows(match: rows)
    }

    /// Two shown rows trade places: the moved rows alone are configured.
    @Test(arguments: VisibleRowsContract.sizes)
    func reorderedRowsConfigureOnlyTheMovedRows(n: Int) async throws {
        let f = try await PaletteListRows(rows: n)
        defer { f.close() }
        _ = f.list.listWork.take()
        var rows = PaletteListRows.rows(n)
        rows.swapAt(1, 3)
        f.show(rows)
        let work = f.list.listWork.take()
        Self.report("swap-two", n, work)
        #expect(work.rowsConfigured <= 2)
        f.expectMountedRows(match: rows)
    }

    /// A query that keeps every other result, reversed, plus a new one, lists exactly the new rows.
    @Test(arguments: VisibleRowsContract.sizes)
    func aReshuffledResultListsTheNewRows(n: Int) async throws {
        let f = try await PaletteListRows(rows: n)
        defer { f.close() }
        let rows = PaletteListRows.rows(n).enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element).reversed()
            + [PaletteListRows.row(n + 1)]
        f.show(rows)
        f.expectMountedRows(match: rows)
    }

    /// Selection follows the row's id through a results update, and a selection change configures no row.
    @Test(arguments: VisibleRowsContract.sizes)
    func selectionFollowsTheRowAndConfiguresNothing(n: Int) async throws {
        let f = try await PaletteListRows(rows: n)
        defer { f.close() }
        _ = f.list.listWork.take()
        f.list.setSelection("item5")
        f.list.setSelection("item6")
        #expect(f.list.listWork.take().rowsConfigured == 0)
        f.show(Array(PaletteListRows.rows(n).dropFirst()))
        // The header, then item1...: item6 is row 6.
        #expect(f.list.table.selectedRow == 6)
    }

    /// A panel size change that keeps every row height asks no height.
    @Test(arguments: VisibleRowsContract.sizes)
    func relayoutWithSameHeightsAsksNoHeight(n: Int) async throws {
        let f = try await PaletteListRows(rows: n)
        defer { f.close() }
        _ = f.list.listWork.take()
        f.list.relayoutRows()
        f.draw()
        let work = f.list.listWork.take()
        Self.report("relayout", n, work)
        #expect(work.rowsLaidOut == 0)
    }
}

/// The palette's result list over `rows` results under one section title, in a window the palette's list size.
@MainActor final class PaletteListRows: VisibleRowsFixture {
    static let name = "command palette results"
    let list: PaletteListView
    let window: NSWindow
    let count: Int

    init(rows count: Int) async throws {
        _ = NSApplication.shared
        self.count = count
        let frame = NSRect(x: 0, y: 0, width: 600, height: PaletteLayout.listHeight)
        window = NSWindow(contentRect: frame.offsetBy(dx: 100, dy: 100), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        list = PaletteListView(frame: frame)
        window.contentView = list
        list.frame = frame
        window.orderFrontRegardless()
        show(Self.rows(count))
    }

    static func row(_ i: Int, title: String? = nil) -> PaletteRow {
        let item = PaletteItem(id: "item\(i)", title: title ?? "Row \(i)", primary: PaletteCommand(id: "run", title: "Run", effect: .perform {}))
        return PaletteRow(item: item, highlights: [], score: 0)
    }

    static func rows(_ count: Int) -> [PaletteRow] { (0..<count).map { row($0) } }

    /// New results, as `PaletteContentView.render` hands them on a results version, then a frame.
    func show(_ rows: [PaletteRow]) {
        list.setSections([PaletteResultSection(section: PaletteSection(id: "results", title: "Results", order: 0), rows: rows)])
        draw()
    }

    func draw() {
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        CATransaction.flush()
    }

    var viewportRows: Int {
        let range = list.table.rows(in: list.table.visibleRect)
        return range.length
    }

    /// One shown result's title changes (a new version of the results with that row renamed).
    func changeOneItem() async throws {
        var rows = Self.rows(count)
        rows[2] = Self.row(2, title: "Row 2 changed")
        show(rows)
    }

    /// From the middle of the list (that move is not measured), one row down.
    func scrollOneRow() async throws -> Bool {
        let clip = list.contentView
        let maxY = max(0, list.table.frame.height - clip.bounds.height)
        guard maxY > 0 else { return false }
        scroll(to: min(maxY / 2, 2_000))
        _ = list.listWork.take()
        scroll(to: clip.bounds.minY + PaletteLayout.rowHeight)
        return true
    }

    private func scroll(to y: CGFloat) {
        let clip = list.contentView
        clip.scroll(to: NSPoint(x: 0, y: y))
        list.reflectScrolledClipView(clip)
        draw()
    }

    /// The palette panel is a fixed size (`PaletteLayout.windowSize`); a size setting change is `relayoutRows`.
    func resizeOneStep() async throws -> Bool { false }

    func close() { window.close() }

    /// The mounted rows' text, by row, against what `rows` lists there.
    func expectMountedRows(match rows: [PaletteRow], sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(list.table.numberOfRows == rows.count + 1, sourceLocation: sourceLocation)
        list.table.enumerateAvailableRowViews { _, row in
            let view = list.table.view(atColumn: 0, row: row, makeIfNecessary: false)
            if row == 0 {
                #expect((view as? PaletteSectionHeaderCell)?.title == "Results", sourceLocation: sourceLocation)
            } else {
                #expect((view as? PaletteRowCell)?.accessibilityLabel() == rows[row - 1].item.title, "row \(row)",
                        sourceLocation: sourceLocation)
            }
        }
    }
}
