import Foundation

struct ShellResult {
    let status: Int32
    let stdout: String
    let stderr: String
}

enum Shell {
    static func run(_ executable: String, _ arguments: [String]) throws -> ShellResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        process.standardInput = FileHandle.nullDevice

        try process.run()
        var errData = Data()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()

        return ShellResult(
            status: process.terminationStatus,
            stdout: String(decoding: outData, as: UTF8.self).trimmed,
            stderr: String(decoding: errData, as: UTF8.self).trimmed
        )
    }
}

enum ConfigScope {
    case global
    case local(URL)

    var arguments: [String] {
        switch self {
        case .global:
            return ["config", "--global"]
        case .local(let repo):
            return ["-C", repo.path, "config", "--local"]
        }
    }
}

enum GitConfig {
    /// 从 Finder 启动的应用拿不到终端里的 PATH，所以按常见位置查找 git
    private static let gitPath: String? = [
        "/opt/homebrew/bin/git",
        "/usr/local/bin/git",
        "/usr/bin/git",
    ].first { FileManager.default.isExecutableFile(atPath: $0) }

    private static func git(_ arguments: [String]) throws -> ShellResult {
        guard let gitPath else { throw AppError.gitNotFound }
        return try Shell.run(gitPath, arguments)
    }

    static func globalIdentity() -> (name: String, email: String) {
        guard let result = try? git(["config", "--global", "--null", "--get-regexp", "^user\\.(name|email)$"]),
              result.status == 0
        else {
            return ("", "")
        }

        var name = ""
        var email = ""
        for entry in result.stdout.split(separator: "\0") {
            let parts = entry.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }
            let value = String(parts[1]).trimmed
            switch parts[0].lowercased() {
            case "user.name":
                name = value
            case "user.email":
                email = value
            default:
                break
            }
        }
        return (name, email)
    }

    private static func get(_ key: String, scope: ConfigScope) -> String? {
        guard let result = try? git(scope.arguments + ["--get", key]), result.status == 0 else {
            return nil
        }
        return result.stdout
    }

    private static func set(_ key: String, _ value: String, scope: ConfigScope) throws {
        let result = try git(scope.arguments + [key, value])
        guard result.status == 0 else {
            throw AppError.commandFailed("写入 \(key) 失败：\(result.stderr)")
        }
    }

    private static func unset(_ key: String, scope: ConfigScope) throws {
        let result = try git(scope.arguments + ["--unset", key])
        // 退出码 5 表示本来就没有这项配置，不算失败
        guard result.status == 0 || result.status == 5 else {
            throw AppError.commandFailed("删除 \(key) 失败：\(result.stderr)")
        }
    }

    static func isRepository(_ url: URL) -> Bool {
        guard let result = try? git(["-C", url.path, "rev-parse", "--is-inside-work-tree"]) else {
            return false
        }
        return result.status == 0 && result.stdout == "true"
    }

    static func apply(_ account: GitAccount, scope: ConfigScope) throws {
        try account.validate()

        let keyPath = account.sshKeyPath.trimmed
        let expandedKey = account.sshKeyPath.expandingTilde
        if !keyPath.isEmpty, !FileManager.default.fileExists(atPath: expandedKey) {
            throw AppError.keyNotFound(expandedKey)
        }

        try set("user.name", account.name.trimmed, scope: scope)
        try set("user.email", account.email.trimmed, scope: scope)

        if !keyPath.isEmpty {
            try set("core.sshCommand", sshCommand(forKey: expandedKey), scope: scope)
        } else if let current = get("core.sshCommand", scope: scope), isManagedSSHCommand(current) {
            try unset("core.sshCommand", scope: scope)
        }
    }

    private static func sshCommand(forKey path: String) -> String {
        let escaped = path.replacingOccurrences(of: "'", with: "'\\''")
        return "ssh -i '\(escaped)' -o IdentitiesOnly=yes"
    }

    private static func isManagedSSHCommand(_ value: String) -> Bool {
        value.hasPrefix("ssh -i ") && value.hasSuffix(" -o IdentitiesOnly=yes")
    }
}
