// SPDX-FileCopyrightText: 2026 Krateos B.V.
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import Testing
@testable import Nextcloud

///
/// The Xenia sign-in (XEN-526) must keep the login web view on the sign-in pages (App Review Guideline 3.1.1, XEN-382)
/// and read the login callback URL the way the server writes it.
///
@Suite("Xenia Restricted Login")
struct XeniaRestrictedLoginTests {
    private let scheme = "nc"

    private func url(_ string: String) throws -> URL {
        try #require(URL(string: string))
    }

    private func decision(_ string: String?, isMainFrame: Bool? = true) throws -> XeniaRestrictedLoginModel.NavigationDecision {
        XeniaRestrictedLoginModel.decision(for: try string.map(url), isMainFrame: isMainFrame, callbackScheme: scheme, policy: .login)
    }

    // MARK: - Navigation

    @Test(arguments: [
        "https://portal.xeniacloud.eu/index.php/login/v2/flow/abc",
        "https://auth.xeniacloud.eu/application/o/authorize/?client_id=x",
        "https://auth.xeniacloud.eu/if/flow/default-authentication-flow/"
    ])
    func allowsSignInPages(_ string: String) throws {
        #expect(try decision(string) == .allow)
    }

    @Test(arguments: [
        "https://auth.xeniacloud.eu/if/flow/xenia-enrollment/",
        "https://xeniacloud.eu/",
        "https://xeniacloud.eu/#personal-pricing",
        "https://xeniacloud.eu/pricing-en/",
        "http://portal.xeniacloud.eu/index.php/login/v2/flow/abc",
        "https://nextcloud.com/signup-ios",
        "mailto:support@xeniacloud.eu"
    ])
    func blocksEverythingElse(_ string: String) throws {
        #expect(try decision(string) == .cancel)
    }

    @Test func blocksNewWindowsEvenOnSignInHosts() throws {
        #expect(try decision("https://portal.xeniacloud.eu/index.php/login/v2/flow/abc", isMainFrame: nil) == .cancel)
    }

    @Test func blocksMissingURL() throws {
        #expect(try decision(nil) == .cancel)
    }

    @Test func callbackInMainFrameEndsTheLogin() throws {
        let callback = "nc://login/server:https://portal.xeniacloud.eu&user:alice&password:secret"
        let expected = try url(callback)
        #expect(try decision(callback) == .callback(expected))
    }

    @Test func callbackFromSubframeOrNewWindowIsRefused() throws {
        let callback = "nc://login/server:https://portal.xeniacloud.eu&user:alice&password:secret"
        #expect(try decision(callback, isMainFrame: false) == .cancel)
        #expect(try decision(callback, isMainFrame: nil) == .cancel)
    }

    @Test func callbackSchemeIsCaseInsensitive() throws {
        let callback = "NC://login/server:https://portal.xeniacloud.eu&user:alice&password:secret"
        let expected = try url(callback)
        #expect(try decision(callback) == .callback(expected))
    }

    // MARK: - Callback parsing

    @Test func readsTheCallback() throws {
        let credentials = XeniaRestrictedLoginModel.credentials(fromCallback: try url("nc://login/server:https://portal.xeniacloud.eu&user:alice+smith&password:app-pass-123"), scheme: scheme)

        let host = try url("https://portal.xeniacloud.eu")

        #expect(credentials?.host == host)
        #expect(credentials?.user == "alice smith")
        #expect(credentials?.password == "app-pass-123")
    }

    @Test(arguments: [
        "nc://login/server:https://portal.xeniacloud.eu&user:alice",
        "nc://login/user:alice&password:secret",
        "nc://login/server:https://portal.xeniacloud.eu&user:&password:secret",
        "nc://other/server:https://portal.xeniacloud.eu&user:alice&password:secret",
        "abc://login/server:https://portal.xeniacloud.eu&user:alice&password:secret"
    ])
    func refusesIncompleteOrForeignCallbacks(_ string: String) throws {
        #expect(XeniaRestrictedLoginModel.credentials(fromCallback: try url(string), scheme: scheme) == nil)
    }

    // MARK: - Account host (XEN-525)

    @Test(arguments: [
        "https://portal.xeniacloud.eu",
        "https://portal.xeniacloud.eu/",
        "https://PORTAL.xeniacloud.eu/nextcloud",
        "https://auth.xeniacloud.eu"
    ])
    func acceptsAccountsOnTheSignInServer(_ string: String) throws {
        let serverURL = try url("https://portal.xeniacloud.eu")
        #expect(XeniaRestrictedLoginModel.isAcceptedAccountHost(try url(string), serverURL: serverURL, policy: .login))
    }

    @Test(arguments: [
        "http://portal.xeniacloud.eu",
        "https://portal.xeniacloud.eu.attacker.example",
        "https://attacker.example",
        "https://xeniacloud.eu",
        "nc://portal.xeniacloud.eu",
        "https:///nohost"
    ])
    func refusesAccountsOnOtherHosts(_ string: String) throws {
        let serverURL = try url("https://portal.xeniacloud.eu")
        #expect(!XeniaRestrictedLoginModel.isAcceptedAccountHost(try url(string), serverURL: serverURL, policy: .login))
    }

    // MARK: - Lost login flow (XEN-632)

    private func pages(_ loginURL: String = "https://portal.xeniacloud.eu/index.php/login/v2/flow/token") throws -> XeniaLoginFlowPages {
        try #require(XeniaLoginFlowPages(loginURL: url(loginURL), pathPrefixes: XeniaRestrictedLoginModel.flowPathPrefixes))
    }

    @Test(arguments: [
        "https://portal.xeniacloud.eu/index.php/login/v2/flow",
        "https://portal.xeniacloud.eu/login/v2/grant?stateToken=x",
        "https://portal.xeniacloud.eu/index.php/login",
        "https://portal.xeniacloud.eu/index.php/apps/user_oidc/code?code=x",
        "https://auth.xeniacloud.eu/if/flow/default-authentication-flow/"
    ])
    func signInPagesBelongToTheFlow(_ string: String) throws {
        #expect(try pages().contains(url(string)))
    }

    @Test(arguments: [
        "https://portal.xeniacloud.eu/",
        "https://portal.xeniacloud.eu/index.php",
        "https://portal.xeniacloud.eu/index.php/apps/dashboard/",
        "https://portal.xeniacloud.eu/index.php/apps/files/",
        "https://portal.xeniacloud.eu/index.php/unsupported",
        "https://portal.xeniacloud.eu/index.php/loginX"
    ])
    func signedInPagesDoNotBelongToTheFlow(_ string: String) throws {
        #expect(try !pages().contains(url(string)))
    }

    @Test func flowPagesKnowAServerInASubdirectory() throws {
        let pages = try pages("https://example.com/cloud/index.php/login/v2/flow/token")

        #expect(try pages.contains(url("https://example.com/cloud/login")))
        #expect(try !pages.contains(url("https://example.com/login")))
    }

    @Test func webViewKeepsABrowserUserAgent() {
        let suffix = XeniaRestrictedLoginModel.applicationNameForUserAgent("Xenia Files", version: OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 0))

        #expect(suffix == "Version/27.2 Mobile/15E148 Safari/604.1 Xenia Files")
    }

    /// Counts the login flows a fake server hands out. Its polls stay pending.
    @MainActor
    private final class FakeServer {
        private(set) var flows = 0

        var server: XeniaRestrictedLoginModel.Server {
            .init(checkStatus: { _, _ in nil },
                  requestFlow: { serverURL, _ in
                      self.flows += 1
                      let login = serverURL.appending(path: "index.php/login/v2/flow/\(self.flows)")
                      return .success(.init(token: "token", endpoint: "endpoint", login: login))
                  },
                  poll: { _, _, _ in nil })
        }
    }

    @MainActor
    private func waitForPage(_ model: XeniaRestrictedLoginModel, endingIn flow: String) async throws {
        for _ in 0..<500 where model.loginPage?.lastPathComponent != flow {
            try await Task.sleep(for: .milliseconds(10))
        }

        try #require(model.loginPage?.lastPathComponent == flow)
    }

    @MainActor
    @Test func aLostFlowIsStartedAgainAtMostTwice() async throws {
        let fake = FakeServer()
        let model = XeniaRestrictedLoginModel(userAgent: nil, server: fake.server) { _, _, _ in }
        let dashboard = try url("https://portal.xeniacloud.eu/index.php/apps/dashboard/")

        model.logIn()
        try await waitForPage(model, endingIn: "1")
        #expect(model.hasLeftFlow(dashboard, isMainFrame: true))
        #expect(!model.hasLeftFlow(dashboard, isMainFrame: false))

        model.restartLoginFlow()
        try await waitForPage(model, endingIn: "2")

        model.restartLoginFlow()
        try await waitForPage(model, endingIn: "3")

        model.restartLoginFlow()
        #expect(model.loginPage == nil)
        #expect(!model.isActive)
        #expect(model.isPresentingAlert)
        #expect(fake.flows == 3)

        // A new attempt starts counting again.
        model.logIn()
        try await waitForPage(model, endingIn: "4")
        model.restartLoginFlow()
        try await waitForPage(model, endingIn: "5")
        model.cancel()
    }

    /// WebKit skips a delegate method whose signature does not match without saying so.
    @MainActor
    @Test func webViewAsksBeforeShowingAPage() {
        let coordinator = XeniaRestrictedLoginWebView.Coordinator(model: XeniaRestrictedLoginModel(userAgent: nil) { _, _, _ in })

        #expect(coordinator.responds(to: NSSelectorFromString("webView:decidePolicyForNavigationResponse:decisionHandler:")))
    }

    // MARK: - Brand

    @Test func userAgentPassesTheServerClientVersionCheck() throws {
        // Same shape as the server's IRequest::USER_AGENT_CLIENT_IOS; the minimum is richdocuments 12 (XEN-408).
        let match = try #require(userAgent.wholeMatch(of: #/Mozilla/5\.0 \(iOS\) Nextcloud-iOS/([^ -]+)-Xenia/#))
        #expect(String(match.1).compare("34.1.2", options: .numeric) != .orderedAscending)
    }

    @MainActor
    @Test func defaultsComeFromTheBrand() {
        let model = XeniaRestrictedLoginModel(userAgent: nil) { _, _, _ in }

        #expect(model.serverAddress == NCBrandOptions.shared.loginBaseUrl)
        #expect(model.callbackScheme == "nc")
        #expect(model.loginClientName == "Xenia Files (iOS)")
        #expect(model.policy == .login)
    }
}
