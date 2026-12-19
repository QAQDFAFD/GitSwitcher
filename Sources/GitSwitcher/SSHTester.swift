import Foundation

enum SSHTester {
    struct Outcome {
        let success: Bool
        let message: String
    }

    static func test(keyPath: String, host: String) async -> Outcome {
        let expanded = keyPath.expandingTilde
        let trimmedHost = host.trimmed
        let target = trimmedHost.isEmpty ? GitAccount.defaultHost : trimmedHost

        return await Task.detached(priority: .userInitiated) { () -> Outcome in
            do {
                let result = try Shell.run("/usr/bin/ssh", [
                    "-T",
                    "-i", expanded,
                    "-o", "IdentitiesOnly=yes",
                    "-o", "BatchMode=yes",
                    "-o", "StrictHostKeyChecking=accept-new",
                    "-o", "ConnectTimeout=8",
                    "git@\(target)",
                ])
                let lines = (result.stdout + "\n" + result.stderr)
                    .split(separator: "\n")
                    .map { String($0).trimmed }
                    .filter { !$0.isEmpty }

                // GitHub / Gitee 回复 successfully authenticated，GitLab 回复 Welcome to GitLab
                if let line = lines.first(where: {
                    $0.contains("successfully authenticated") || $0.contains("Welcome to GitLab")
                }) {
                    return Outcome(success: true, message: line)
                }
                let detail = lines.last ?? "没有输出（退出码 \(result.status)）"
                return Outcome(success: false, message: "连接失败：\(detail)")
            } catch {
                return Outcome(success: false, message: "无法执行 ssh：\(error.localizedDescription)")
            }
        }.value
    }
}
