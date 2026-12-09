import Foundation
import Testing
@testable import LasenStock

private struct FakeError: Error {}

/// A fake Firestore write: the test decides when the "server" confirms it.
@MainActor
private final class FakeWrite {
    var completions: [(Error?) -> Void] = []
    var calls = 0

    func operation(_ done: @escaping (Error?) -> Void) {
        calls += 1
        completions.append(done)
    }

    func confirm(_ index: Int = 0, error: Error? = nil) {
        completions[index](error)
    }
}

@MainActor
@Suite("Sync status counter (spec §7)")
struct SyncMonitorTests {
    @Test func countsWritesUntilTheServerConfirms() async {
        let sync = SyncMonitor(defaults: Fixture.freshDefaults())
        let fake = FakeWrite()
        sync.write("a count") { fake.operation($0) }
        sync.write("a count") { fake.operation($0) }
        #expect(sync.pending == 2)

        fake.confirm(0)
        #expect(await waitUntil { sync.pending == 1 })
        fake.confirm(1)
        #expect(await waitUntil { sync.pending == 0 })
        #expect(sync.saveError == nil)
    }

    @Test func waitingCountSurvivesARestart() async {
        let defaults = Fixture.freshDefaults()
        let first = SyncMonitor(defaults: defaults)
        first.write("a count") { _ in }   // never confirmed, e.g. phone offline then app killed
        first.write("a count") { _ in }
        let afterRestart = SyncMonitor(defaults: defaults)
        #expect(afterRestart.pending == 2)
    }

    @Test func failedWriteShowsAnErrorAndCanBeRetried() async {
        let sync = SyncMonitor(defaults: Fixture.freshDefaults())
        let fake = FakeWrite()
        sync.write("Onion closing count") { fake.operation($0) }
        fake.confirm(0, error: FakeError())
        #expect(await waitUntil { sync.saveError != nil })
        #expect(sync.saveError == "Couldn't save Onion closing count")
        #expect(sync.pending == 0)

        sync.retry()
        #expect(fake.calls == 2)          // the same write ran again
        #expect(sync.saveError == nil)
        #expect(sync.pending == 1)
        fake.confirm(1)
        #expect(await waitUntil { sync.pending == 0 })
        #expect(sync.saveError == nil)
    }

    @Test func dismissClearsTheError() async {
        let sync = SyncMonitor(defaults: Fixture.freshDefaults())
        sync.write("x") { $0(FakeError()) }
        #expect(await waitUntil { sync.saveError != nil })
        sync.dismissError()
        #expect(sync.saveError == nil)
        sync.retry()                       // nothing to retry any more
        #expect(sync.pending == 0)
    }

    @Test func signOutResetsEverything() async {
        let defaults = Fixture.freshDefaults()
        let sync = SyncMonitor(defaults: defaults)
        sync.write("x") { _ in }
        sync.resetForSignOut()
        #expect(sync.pending == 0)
        #expect(SyncMonitor(defaults: defaults).pending == 0)
    }

    @Test func countNeverGoesBelowZero() async {
        let defaults = Fixture.freshDefaults()
        let sync = SyncMonitor(defaults: defaults)
        let fake = FakeWrite()
        sync.write("x") { fake.operation($0) }
        sync.resetForSignOut()             // count reset while a write is still in flight
        fake.confirm(0)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(sync.pending == 0)
    }
}
