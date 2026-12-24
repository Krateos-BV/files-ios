// SPDX-FileCopyrightText: 2026 Krateos B.V.
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import NextcloudKit
import SwiftUI

///
/// Drives the Xenia sign-in (XEN-526): Login Flow v2 against the one Xenia server, with the login page shown in an
/// in-app web view that is kept on the sign-in pages by ``NCWebNavigationPolicy/login``.
///
/// Upstream's login (NextcloudKitUI's `ServerAddressView`, from nextcloud/ios 35.3.1) opens the login page in
/// `ASWebAuthenticationSession`, which cannot restrict navigation. App Review (Guideline 3.1.1) must not be able to
/// reach plans or pricing from the sign-in screen (XEN-382), so Xenia Files uses this model and
/// ``XeniaRestrictedLoginView`` instead whenever `NCBrandOptions.use_restricted_login_web_view` is on.
///
/// The model knows nothing about accounts: the host creates the account in ``AddAccountHandler`` and may resolve a
/// failed server check (certificate trust, http fallback) in ``ServerErrorHandler``.
///
@MainActor
@Observable
final class XeniaRestrictedLoginModel {
    typealias AddAccountHandler = @MainActor (_ host: URL, _ user: String, _ password: String) async throws -> Void
    typealias ServerErrorHandler = @MainActor (_ error: NKError, _ serverURL: URL) async -> Recovery

    /// How the login continues after the server status check failed.
    enum Recovery: Equatable {
        /// Start over with this address, e.g. after trusting a certificate.
        case retry(URL)

        /// End the login silently, e.g. when the user declined.
        case cancel

        /// Show the error.
        case presentError
    }

    /// What the login web view does with a navigation.
    enum NavigationDecision: Equatable {
        case allow
        case cancel

        /// The login page redirected to the login callback URL, which carries the credentials.
        case callback(URL)
    }

    struct Credentials: Equatable {
        let host: URL
        let user: String
        let password: String
    }

    // MARK: - State observed by the view

    /// Whether a login is running, which disables the log in button.
    private(set) var isActive = false

    /// The login page to show in the web view, `nil` while none is shown.
    var loginPage: URL?

    var errorMessage: String?
    var isPresentingAlert = false

    // MARK: - Configuration

    let serverAddress: String
    let userAgent: String?

    /// The `User-Agent` of the request that opens a login flow, and of no other request. The server keeps it as the name
    /// of the client: the sign-in page asks to grant it access, and the security settings list the app password
    /// under it (XEN-606). Everything else, including push registration, needs ``userAgent``.
    let loginClientName: String

    let policy: NCWebNavigationPolicy

    /// The scheme of the login callback URL, lowercased and without `://`.
    let callbackScheme: String

    @ObservationIgnored private let addAccount: AddAccountHandler
    @ObservationIgnored private let onServerError: ServerErrorHandler?
    @ObservationIgnored private var loginTask: Task<Void, Never>?

    /// The server the running login flow was started on, which the account must be on as well.
    @ObservationIgnored private var flowServerURL: URL?

    /// Matches the lifetime of a login flow token on the server.
    private static let pollingTimeout: Duration = .seconds(20 * 60)

    init(serverAddress: String = NCBrandOptions.shared.loginBaseUrl,
         userAgent: String?,
         loginClientName: String = "\(NCBrandOptions.shared.brand) (iOS)",
         callbackScheme: String = NCBrandOptions.shared.webLoginAutenticationProtocol,
         policy: NCWebNavigationPolicy = .login,
         onServerError: ServerErrorHandler? = nil,
         addAccount: @escaping AddAccountHandler) {
        self.serverAddress = serverAddress
        self.userAgent = userAgent
        self.loginClientName = loginClientName
        self.callbackScheme = callbackScheme.replacingOccurrences(of: "://", with: "").lowercased()
        self.policy = policy
        self.onServerError = onServerError
        self.addAccount = addAccount
    }

    // MARK: - Login flow

    func logIn() {
        guard let serverURL = URL(string: serverAddress), serverURL.scheme?.lowercased() == "https" else {
            present(error: NSLocalizedString("_login_url_error_", value: "URL error, please verify your server URL", comment: ""))
            return
        }

        start(serverURL: serverURL)
    }

    private func start(serverURL: URL) {
        loginTask?.cancel()
        isActive = true
        flowServerURL = serverURL

        loginTask = Task {
            let options = NKRequestOptions(customUserAgent: userAgent)
            let status = await NextcloudKit.shared.getServerStatusAsync(serverUrl: serverURL.absoluteString, options: options)

            guard !Task.isCancelled else { return }

            if case .failure(let error) = status.result {
                await recover(from: error, serverURL: serverURL)
                return
            }

            let flow = await NextcloudKit.shared.getLoginFlowV2Async(serverUrl: serverURL.absoluteString,
                                                                     options: NKRequestOptions(customUserAgent: loginClientName))

            guard !Task.isCancelled else { return }

            guard flow.error == .success,
                  let token = flow.token,
                  let endpoint = flow.endpoint,
                  let login = flow.login.flatMap({ URL(string: $0) }) else {
                endLogin(flow.error == .success ? NKError.invalidData : flow.error)
                return
            }

            // The login page itself must be one the policy allows, or the web view would show nothing.
            guard policy.allows(login, isMainFrame: true) else {
                nkLog(error: "Xenia login: the server's login page \(login.absoluteString) is outside the sign-in hosts.")
                endLogin(NKError.urlError)
                return
            }

            loginPage = login
            await poll(token: token, endpoint: endpoint, options: options)
        }
    }

    private func recover(from error: NKError, serverURL: URL) async {
        nkLog(error: "Xenia login: server check failed: \(error.errorDescription)")

        let recovery = await onServerError?(error, serverURL) ?? .presentError

        guard !Task.isCancelled else { return }

        switch recovery {
        case .retry(let url):
            // A retry may only move to another https address on the sign-in hosts, never to http.
            if policy.allows(url, isMainFrame: true) {
                start(serverURL: url)
            } else {
                endLogin(error)
            }
        case .cancel:
            cancel()
        case .presentError:
            endLogin(error)
        }
    }

    private func poll(token: String, endpoint: String, options: NKRequestOptions) async {
        let deadline = ContinuousClock.now + Self.pollingTimeout

        while !Task.isCancelled {
            guard ContinuousClock.now < deadline else {
                endLogin(NKError(error: URLError(.timedOut)))
                return
            }

            let result = await NextcloudKit.shared.getLoginFlowV2PollAsync(token: token, endpoint: endpoint, options: options)

            guard !Task.isCancelled else { return }

            if result.error == .success,
               let server = result.server.flatMap({ URL(string: $0) }),
               let user = result.loginName,
               let password = result.appPassword {
                complete(Credentials(host: server, user: user, password: password))
                return
            }

            // Pending (404) or a network blip while the user is on the login page: keep polling until the deadline.
            try? await Task.sleep(for: .seconds(1))
        }
    }

    ///
    /// Called by the web view for the login callback URL, which some login pages redirect to instead of waiting for polling.
    ///
    func handleCallback(_ url: URL) {
        guard let credentials = Self.credentials(fromCallback: url, scheme: callbackScheme) else {
            nkLog(error: "Xenia login: unreadable login callback.")
            return
        }

        complete(credentials)
    }

    private func complete(_ credentials: Credentials) {
        // The polling result and the callback come from the server and the login page: never create an account on
        // a host other than the server the flow was started on or the sign-in hosts (XEN-525, QA nit from XEN-526).
        guard let flowServerURL, Self.isAcceptedAccountHost(credentials.host, serverURL: flowServerURL, policy: policy) else {
            nkLog(error: "Xenia login: refused an account on \(credentials.host.absoluteString), not the sign-in server.")
            endLogin(NKError.urlError)
            return
        }

        loginTask?.cancel()
        loginTask = nil
        loginPage = nil
        isActive = true

        // Not a child of the login task, which was just cancelled.
        Task {
            do {
                try await addAccount(credentials.host, credentials.user, credentials.password)
            } catch {
                nkLog(error: "Xenia login: adding the account failed: \(error)")
                present(error: (error as? NKError)?.errorDescription ?? error.localizedDescription)
            }

            isActive = false
        }
    }

    ///
    /// Stops the login, for example when the user closes the login page.
    ///
    func cancel() {
        loginTask?.cancel()
        loginTask = nil
        flowServerURL = nil
        loginPage = nil
        isActive = false
    }

    private func endLogin(_ error: NKError) {
        cancel()
        present(error: error.errorDescription)
    }

    private func present(error: String) {
        errorMessage = error
        isPresentingAlert = true
    }

    // MARK: - Pure decisions (unit tested)

    ///
    /// The decision for a navigation in the login web view: the login callback URL ends the login, everything else must pass `policy`.
    ///
    /// - Parameter isMainFrame: `true` for the main frame, `false` for a subframe, `nil` for a new window.
    ///
    nonisolated static func decision(for url: URL?, isMainFrame: Bool?, callbackScheme: String, policy: NCWebNavigationPolicy) -> NavigationDecision {
        if let url, url.scheme?.lowercased() == callbackScheme.lowercased() {
            // Only the main frame may hand over credentials.
            return isMainFrame == true ? .callback(url) : .cancel
        }

        return policy.allows(url, isMainFrame: isMainFrame) ? .allow : .cancel
    }

    ///
    /// Whether an account may be created on `host`: HTTPS, and either the host of the server the login flow was started
    /// on or a host the sign-in policy allows. Paths are not compared, a Nextcloud may live in a subdirectory.
    ///
    nonisolated static func isAcceptedAccountHost(_ host: URL, serverURL: URL, policy: NCWebNavigationPolicy) -> Bool {
        guard host.scheme?.lowercased() == "https", let accountHost = host.host?.lowercased(), !accountHost.isEmpty else {
            return false
        }

        if accountHost == serverURL.host?.lowercased() {
            return true
        }

        return policy.allows(host, isMainFrame: true)
    }

    ///
    /// Reads `nc://login/server:<url>&user:<name>&password:<app password>`. `+` in the user name stands for a space.
    ///
    nonisolated static func credentials(fromCallback url: URL, scheme: String) -> Credentials? {
        guard url.scheme?.lowercased() == scheme.lowercased(), url.host?.lowercased() == "login" else {
            return nil
        }

        var server: String?
        var user: String?
        var password: String?

        for part in url.path.split(separator: "&").map(String.init) {
            let trimmed = part.hasPrefix("/") ? String(part.dropFirst()) : part

            if trimmed.hasPrefix("server:") {
                server = String(trimmed.dropFirst("server:".count))
            } else if trimmed.hasPrefix("user:") {
                user = String(trimmed.dropFirst("user:".count)).replacingOccurrences(of: "+", with: " ")
            } else if trimmed.hasPrefix("password:") {
                password = String(trimmed.dropFirst("password:".count))
            }
        }

        guard let server, let host = URL(string: server), host.scheme != nil,
              let user, !user.isEmpty,
              let password, !password.isEmpty else {
            return nil
        }

        return Credentials(host: host, user: user, password: password)
    }
}
