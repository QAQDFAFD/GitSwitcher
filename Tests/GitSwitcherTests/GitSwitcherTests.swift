import AppKit
import XCTest
@testable import GitSwitcher

final class GitSwitcherTests: XCTestCase {
    func testDecodeLegacyAccountMissingIconAndOptionalFields() throws {
        let legacyJSON = Data("""
        [
          {
            "id": "11111111-1111-1111-1111-111111111111",
            "label": "公司",
            "name": "Alice",
            "email": "alice@example.com"
          },
          {}
        ]
        """.utf8)

        let accounts = try JSONDecoder().decode([GitAccount].self, from: legacyJSON)
        XCTAssertEqual(accounts.count, 2)

        XCTAssertEqual(accounts[0].id, UUID(uuidString: "11111111-1111-1111-1111-111111111111"))
        XCTAssertEqual(accounts[0].label, "公司")
        XCTAssertEqual(accounts[0].name, "Alice")
        XCTAssertEqual(accounts[0].email, "alice@example.com")
        XCTAssertEqual(accounts[0].sshKeyPath, "")
        XCTAssertEqual(accounts[0].host, GitAccount.defaultHost)
        XCTAssertEqual(accounts[0].icon, GitAccount.defaultIcon)

        XCTAssertEqual(accounts[1].label, "")
        XCTAssertEqual(accounts[1].name, "")
        XCTAssertEqual(accounts[1].email, "")
        XCTAssertEqual(accounts[1].sshKeyPath, "")
        XCTAssertEqual(accounts[1].host, GitAccount.defaultHost)
        XCTAssertEqual(accounts[1].icon, GitAccount.defaultIcon)
    }

    func testAccountIconsChoicesResolveToValidSystemSymbols() {
        XCTAssertTrue(AccountIcons.choices.contains(GitAccount.defaultIcon))
        for name in AccountIcons.choices {
            XCTAssertNotNil(
                NSImage(systemSymbolName: name, accessibilityDescription: nil),
                "Missing system symbol: \(name)"
            )
        }
    }
}
