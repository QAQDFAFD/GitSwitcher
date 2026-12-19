import AppKit
import SwiftUI

@MainActor
struct MenuContent: View {
    @EnvironmentObject private var store: AccountStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(headerText)

        Divider()

        if store.accounts.isEmpty {
            Text("还没有账号，打开「管理账号」添加")
        } else {
            let currentID = store.currentAccount?.id
            ForEach(store.accounts) { account in
                Toggle(isOn: Binding(
                    get: { currentID == account.id },
                    set: { _ in store.switchGlobal(to: account) }
                )) {
                    Label("\(account.displayLabel)（\(account.email)）", systemImage: account.icon)
                }
            }
        }

        Divider()

        Button("管理账号…") {
            openWindow(id: GitSwitcherApp.manageWindowID)
            NSApp.activate(ignoringOtherApps: true)
        }
        .keyboardShortcut(",")

        Toggle("登录时自动启动", isOn: Binding(
            get: { store.launchAtLogin },
            set: { store.setLaunchAtLogin($0) }
        ))

        Divider()

        Button("退出") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private var headerText: String {
        guard store.hasGlobalIdentity else { return "全局 Git 身份未配置" }
        let prefix = store.currentAccount == nil ? "当前（未保存）" : "当前"
        return "\(prefix)：\(store.globalSummary)"
    }
}
