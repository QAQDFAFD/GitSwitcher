import Foundation

struct GitAccount: Identifiable, Codable, Hashable {
    static let defaultIcon = "person.crop.circle"
    static let defaultHost = "github.com"

    var id = UUID()
    var label: String = ""
    var name: String = ""
    var email: String = ""
    var sshKeyPath: String = ""
    var host: String = GitAccount.defaultHost
    var icon: String = GitAccount.defaultIcon

    var displayLabel: String {
        let trimmedLabel = label.trimmed
        if !trimmedLabel.isEmpty { return trimmedLabel }
        let trimmedName = name.trimmed
        if !trimmedName.isEmpty { return trimmedName }
        return "未命名账号"
    }

    func validate() throws {
        if name.trimmed.isEmpty {
            throw AppError.invalidAccount("用户名不能为空，请先填写「用户名」。")
        }
        let mail = email.trimmed
        if mail.isEmpty || !mail.contains("@") {
            throw AppError.invalidAccount("邮箱格式不正确，请检查「邮箱」。")
        }
    }
}

extension GitAccount {
    enum CodingKeys: String, CodingKey {
        case id, label, name, email, sshKeyPath, host, icon
    }

    init(from decoder: Decoder) throws {
        self.init()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? id
        label = try container.decodeIfPresent(String.self, forKey: .label) ?? label
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? name
        email = try container.decodeIfPresent(String.self, forKey: .email) ?? email
        sshKeyPath = try container.decodeIfPresent(String.self, forKey: .sshKeyPath) ?? sshKeyPath
        host = try container.decodeIfPresent(String.self, forKey: .host) ?? host
        icon = try container.decodeIfPresent(String.self, forKey: .icon) ?? icon
    }
}

enum AppError: LocalizedError {
    case gitNotFound
    case commandFailed(String)
    case invalidAccount(String)
    case notARepository(String)
    case keyNotFound(String)

    var errorDescription: String? {
        switch self {
        case .gitNotFound:
            return "没有找到 git。请先运行 xcode-select --install 安装命令行工具，或用 Homebrew 安装 git。"
        case .commandFailed(let message), .invalidAccount(let message):
            return message
        case .notARepository(let path):
            return "\(path) 不是 Git 仓库，请选择包含 .git 的项目目录。"
        case .keyNotFound(let path):
            return "找不到私钥文件 \(path)，请检查「私钥路径」。"
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var expandingTilde: String { (trimmed as NSString).expandingTildeInPath }
}
