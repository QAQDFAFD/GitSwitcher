import AppKit
import Foundation
import ServiceManagement
import SwiftUI

@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var accounts: [GitAccount] = []
    @Published private(set) var globalName = ""
    @Published private(set) var globalEmail = ""
    @Published private(set) var status: String?
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    private let fileURL: URL
    private let configPaths: [String]
    private var statusTask: Task<Void, Never>?
    private var lastConfigStamp: Date?
    private var timer: Timer?

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = support.appendingPathComponent("GitSwitcher", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("accounts.json")

        let home = FileManager.default.homeDirectoryForCurrentUser
        configPaths = [
            home.appendingPathComponent(".gitconfig").path,
            home.appendingPathComponent(".config/git/config").path,
        ]

        load()
        refreshCurrent()
        if accounts.isEmpty {
            importCurrent()
        }
        startWatchingConfig()
    }

    deinit {
        timer?.invalidate()
        statusTask?.cancel()
    }

    var hasGlobalIdentity: Bool { !globalEmail.isEmpty }

    var currentAccount: GitAccount? {
        guard hasGlobalIdentity else { return nil }
        return accounts.first {
            $0.email.trimmed.caseInsensitiveCompare(globalEmail) == .orderedSame
                && $0.name.trimmed == globalName
        }
    }

    var menuBarDisplay: (title: String, icon: String) {
        let current = currentAccount
        return (current?.displayLabel ?? "Git", current?.icon ?? GitAccount.defaultIcon)
    }

    var globalSummary: String {
        if globalName.isEmpty && globalEmail.isEmpty { return "未配置" }
        return "\(globalName) <\(globalEmail)>"
    }

    func refreshCurrent() {
        let identity = GitConfig.globalIdentity()
        if globalName != identity.name { globalName = identity.name }
        if globalEmail != identity.email { globalEmail = identity.email }
    }

    func switchGlobal(to account: GitAccount) {
        do {
            try GitConfig.apply(account, scope: .global)
            refreshCurrent()
            lastConfigStamp = configStamp()
            flash("已设为全局账号：\(account.displayLabel)")
        } catch {
            presentError(error)
        }
    }

    func apply(_ account: GitAccount, toRepository url: URL) {
        do {
            guard GitConfig.isRepository(url) else { throw AppError.notARepository(url.path) }
            try GitConfig.apply(account, scope: .local(url))
            flash("已应用到仓库 \(url.lastPathComponent)：\(account.displayLabel)")
        } catch {
            presentError(error)
        }
    }

    @discardableResult
    func addAccount() -> GitAccount {
        let account = GitAccount(label: "新账号")
        accounts.append(account)
        save()
        return account
    }

    @discardableResult
    func importCurrent() -> GitAccount? {
        guard hasGlobalIdentity else { return nil }
        if let existing = currentAccount { return existing }
        let account = GitAccount(label: "当前账号", name: globalName, email: globalEmail)
        accounts.append(account)
        save()
        return account
    }

    func delete(ids: Set<GitAccount.ID>) {
        let previousCount = accounts.count
        accounts.removeAll { ids.contains($0.id) }
        if accounts.count != previousCount {
            save()
        }
    }

    func move(from source: IndexSet, to destination: Int) {
        accounts.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func binding(for id: GitAccount.ID) -> Binding<GitAccount>? {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return nil }
        let fallback = accounts[index]
        return Binding(
            get: { self.accounts.first(where: { $0.id == id }) ?? fallback },
            set: { newValue in
                guard let i = self.accounts.firstIndex(where: { $0.id == id }),
                      self.accounts[i] != newValue
                else { return }
                self.accounts[i] = newValue
                self.save()
            }
        )
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            presentError(error)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func startWatchingConfig() {
        lastConfigStamp = configStamp()
        let timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.checkConfigChanged()
            }
        }
        timer.tolerance = 1.0
        self.timer = timer
    }

    private func checkConfigChanged() {
        let stamp = configStamp()
        guard stamp != lastConfigStamp else { return }
        lastConfigStamp = stamp
        refreshCurrent()
    }

    private func configStamp() -> Date? {
        configPaths
            .compactMap { (try? FileManager.default.attributesOfItem(atPath: $0))?[.modificationDate] as? Date }
            .max()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            accounts = try JSONDecoder().decode([GitAccount].self, from: data)
        } catch {
            let backup = fileURL.appendingPathExtension("bak")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: fileURL, to: backup)
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(accounts) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private func flash(_ message: String) {
        status = message
        statusTask?.cancel()
        statusTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.status = nil
        }
    }

    private func presentError(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "操作没有完成"
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.runModal()
    }
}
