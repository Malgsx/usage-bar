import Foundation

/// Same limits-only request as the Refresh button in T3 Code's Usage view.
enum T3Refresh {
    private struct Runtime: Decodable { let port: UInt16 }
    private struct Reply: Decodable {
        let requestId: String?
        let exit: Exit?
        struct Exit: Decodable { let _tag: String }
    }

    static func request() async -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".t3")
        do {
            let data = try Data(contentsOf: home.appendingPathComponent("userdata/server-runtime.json"))
            let runtime = try JSONDecoder().decode(Runtime.self, from: data)
            guard let url = URL(string: "ws://127.0.0.1:\(runtime.port)/ws?orchestrationProtocol=2"),
                  let token = sessionToken(home: home) else { return false }
            var request = URLRequest(url: url, timeoutInterval: 10)
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
            let config = URLSessionConfiguration.ephemeral
            config.connectionProxyDictionary = [:]
            let session = URLSession(configuration: config)
            let socket = session.webSocketTask(with: request)
            socket.resume()
            let timeout = Task {
                try await Task.sleep(for: .seconds(35))
                socket.cancel()
            }
            defer {
                timeout.cancel()
                socket.cancel(with: .normalClosure, reason: nil)
                session.invalidateAndCancel()
            }
            try await socket.send(.string(#"{"_tag":"Request","id":"1","tag":"server.refreshProviders","payload":{"limitsOnly":true,"fresh":true,"omitProviders":true},"headers":[]}"#))
            while true {
                let bytes: Data
                switch try await socket.receive() {
                case .string(let text): bytes = Data(text.utf8)
                case .data(let data): bytes = data
                @unknown default: return false
                }
                let reply = try JSONDecoder().decode(Reply.self, from: bytes)
                if reply.requestId == "1", let exit = reply.exit { return exit._tag == "Success" }
            }
        } catch { return false }
    }

    // A short-lived, read-only session issued locally. Never persist or log the bearer.
    private static func sessionToken(home: URL) -> String? {
        let process = Process()
        process.executableURL = home.appendingPathComponent("bin/t3")
        process.arguments = ["auth", "session", "issue", "--scope", "orchestration:read",
                             "--ttl", "45s", "--label", "Usage Bar refresh", "--token-only"]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        do { try process.run() } catch { return nil }
        guard done.wait(timeout: .now() + 8) == .success else {
            process.terminate()
            return nil
        }
        guard process.terminationStatus == 0,
              let data = try? pipe.fileHandleForReading.read(upToCount: 8192),
              let token = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty, !token.contains(where: \.isWhitespace) else { return nil }
        return token
    }
}
