import Foundation

@main
struct AccountTests {
    @MainActor
    static func main() async throws {
        let defaults = try UsageAccount.accounts(settings: nil)
        precondition(defaults.map(\.id) == ["antigravity", "claudeAgent", "codex"])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let caches = root.appendingPathComponent("caches")
        let settings = root.appendingPathComponent("userdata/settings.json")
        for directory in [caches, settings.deletingLastPathComponent()] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        // FSEvents ignores writes from Usage Bar itself. Publish as a separate process like T3.
        func publish(_ data: Data, to target: URL) throws {
            let staging = root.appendingPathComponent("staging")
            try data.write(to: staging)
            let move = try Process.run(URL(fileURLWithPath: "/bin/mv"), arguments: [staging.path, target.path])
            move.waitUntilExit()
            precondition(move.terminationStatus == 0)
        }
        func configure(_ name: String, enabled: Bool = true) throws {
            try publish(Data("""
            {"providerInstances":{
              "antigravity":{"driver":"antigravity","enabled":false},
              "claudeAgent":{"driver":"claudeAgent","enabled":false},
              "codex":{"driver":"codex","displayName":"Work"},
              "second":{"driver":"codex","displayName":"\(name)","enabled":\(enabled)},
              "../invalid":{"driver":"codex"},
              "ignored":{"driver":"other"}
            }}
            """.utf8), to: settings)
        }
        func update(_ id: String, used: Int) throws {
            try publish(Data("""
            {"usageLimits":{"windows":[{"id":"main","kind":"session","usedPercent":\(used)}]}}
            """.utf8), to: caches.appendingPathComponent(id + ".json"))
        }
        func waitFor(line: UInt = #line, _ condition: () -> Bool) async throws {
            for _ in 0..<140 {
                if condition() { return }
                try await Task.sleep(for: .milliseconds(50))
            }
            fatalError("Timed out waiting for account update", line: line)
        }
        try configure("Personal")
        try update("codex", used: 10)
        try update("second", used: 30)
        let store = UsageStore(cacheDir: caches)
        try await waitFor { store.providers.count == 2 }
        precondition(store.providers.map(\.remainingPercent) == [90, 70])
        store.select("second")
        let reopened = UsageStore(cacheDir: caches)
        try await waitFor { reopened.selectedUsage?.id == "second" }
        try configure("Work")
        try await waitFor { store.selectedUsage?.account.displayName == "Work · second" }
        precondition(store.providers.first?.account.displayName == "Work · codex")
        try update("second", used: 60)
        try await waitFor { store.selectedUsage?.remainingPercent == 40 }
        precondition(store.explosionTriggers["second"] != nil && store.explosionTriggers["codex"] == nil)
        func creditUpdate(_ used: Int, _ count: Int, expiry: String = "2099-01-01T00:00:00Z") throws {
            try publish(Data("""
            {"usageLimits":{"resetCredits":{"availableCount":\(count),"nextExpiresAt":"\(expiry)"},
             "windows":[{"id":"main","kind":"session","usedPercent":\(used)}]}}
            """.utf8), to: caches.appendingPathComponent("second.json"))
        }
        var pinnedRefills = 0
        store.onPinnedRefill = { before, after in
            precondition(before == 20 && after == 95)
            pinnedRefills += 1
        }
        try creditUpdate(80, 3, expiry: "2000-01-01T00:00:00Z")
        try await waitFor { store.selectedUsage?.bankedResets == 3 }
        try creditUpdate(0, 2)
        try await waitFor { store.selectedUsage?.bankedResets == 2 }
        precondition(pinnedRefills == 0, "Expired credit must not trigger a reset")
        try creditUpdate(80, 2)
        try await waitFor { store.selectedUsage?.remainingPercent == 20 }
        try creditUpdate(5, 1)
        try await waitFor { pinnedRefills == 1 }
        precondition(store.refills.isEmpty)
        store.popoverWillOpen()
        precondition(store.refills["second"]?.previous.remainingPercent == 20)
        precondition(store.refills["codex"] == nil)
        try await waitFor { store.refills.isEmpty }
        store.popoverDidClose()
        store.popoverWillOpen()
        precondition(store.refills.isEmpty && pinnedRefills == 1)
        store.select("codex")
        try creditUpdate(75, 1)
        try await waitFor { store.providers.last?.remainingPercent == 25 }
        try creditUpdate(0, 0)
        try await waitFor { store.refills["second"] != nil }
        precondition(pinnedRefills == 1, "An unpinned reset must leave the menu item alone")
        try configure("Work", enabled: false)
        try await waitFor { store.providers.count == 1 && store.selectedProvider == "codex" }
        let manual = UsageStore(cacheDir: caches) {
            // Same-process writes are ignored by FSEvents, so only the button reload can see this.
            let data = Data("""
            {"usageLimits":{"checkedAt":"2026-01-01T00:00:00Z","windows":[{"id":"main","kind":"session","usedPercent":21}]}}
            """.utf8)
            try? data.write(to: caches.appendingPathComponent("codex.json"), options: .atomic)
            return true
        }
        try await waitFor { manual.providers.count == 1 }
        manual.refreshNow()
        manual.refreshNow()
        precondition(manual.refreshStatus == .refreshing)
        try await waitFor { manual.refreshStatus == .updated }
        precondition(manual.selectedUsage?.remainingPercent == 79)
        manual.refreshNow()
        try await waitFor { manual.refreshStatus == .unchanged }
        let offline = UsageStore(cacheDir: caches) { false }
        offline.refreshNow()
        try await waitFor { offline.refreshStatus == .cached }
        precondition(offline.selectedUsage?.remainingPercent == 79)

        // Dynamic providers: any enabled cache reporting usageLimits is picked up automatically
        try publish(Data("""
        {"driver":"cursor","displayName":"Grok Build","enabled":true,
         "usageLimits":{"windows":[{"id":"totalPercentUsed","kind":"monthly","label":"Overall","usedPercent":12}]}}
        """.utf8), to: caches.appendingPathComponent("cursor.json"))
        try publish(Data("""
        {"driver":"acpRegistry","displayName":"Amp","enabled":true}
        """.utf8), to: caches.appendingPathComponent("acpRegistry_amp.json"))
        try publish(Data("""
        {"driver":"opencode","displayName":"OpenCode","enabled":false,
         "usageLimits":{"windows":[{"id":"main","kind":"monthly","usedPercent":5}]}}
        """.utf8), to: caches.appendingPathComponent("opencode.json"))
        try publish(Data("""
        {"driver":"future","displayName":"Future AI","enabled":true,
         "usageLimits":{"windows":[{"id":"main","kind":"session","usedPercent":25}]}}
        """.utf8), to: caches.appendingPathComponent("future.json"))
        let dynamic = UsageStore(cacheDir: caches)
        try await waitFor { dynamic.providers.count == 3 }
        precondition(dynamic.providers.map(\.id) == ["codex", "future", "cursor"])
        precondition(dynamic.providers.map(\.account.displayName) == ["Work", "Future AI", "Grok Build"])
        precondition(dynamic.providers.first { $0.id == "cursor" }?.remainingPercent == 88)
        precondition(dynamic.providers.first { $0.id == "cursor" }?.provider == .cursor)
        precondition(dynamic.providers.first { $0.id == "future" }?.provider == .other("future"))
        dynamic.select("cursor")
        let reopenedDynamic = UsageStore(cacheDir: caches)
        try await waitFor { reopenedDynamic.selectedUsage?.id == "cursor" }
        print("Account, dynamic provider, reset animation and refresh tests passed")
    }
}
