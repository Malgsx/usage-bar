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
            for _ in 0..<100 {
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
        try configure("Work", enabled: false)
        try await waitFor { store.providers.count == 1 && store.selectedProvider == "codex" }
        print("Account tests passed")
    }
}
