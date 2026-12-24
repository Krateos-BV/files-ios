// SPDX-FileCopyrightText: 2026 Krateos B.V.
// SPDX-License-Identifier: GPL-3.0-or-later

import NextcloudKit
import SwiftUI
@preconcurrency import WebKit

///
/// The Xenia sign-in screen (XEN-526): the brand, one log in button for the Xenia server, and the login page in a
/// web view kept on the sign-in pages. Replaces upstream's `ServerAddressView` while
/// `NCBrandOptions.use_restricted_login_web_view` is on, because that view opens the login page in
/// `ASWebAuthenticationSession`, which cannot keep App Review away from plans and pricing (Guideline 3.1.1, XEN-382).
///
struct XeniaRestrictedLoginView: View {
    @State private var model: XeniaRestrictedLoginModel

    private let backgroundColor: Color
    private let brandImage: Image
    private let onCancel: (@MainActor () -> Void)?

    init(backgroundColor: Color,
         brandImage: Image,
         userAgent: String?,
         onCancel: (@MainActor () -> Void)? = nil,
         onServerError: XeniaRestrictedLoginModel.ServerErrorHandler? = nil,
         addAccount: @escaping XeniaRestrictedLoginModel.AddAccountHandler) {
        self.backgroundColor = backgroundColor
        self.brandImage = brandImage
        self.onCancel = onCancel
        _model = State(initialValue: XeniaRestrictedLoginModel(userAgent: userAgent, onServerError: onServerError, addAccount: addAccount))
    }

    private var foregroundColor: Color {
        NCBrandColor.shared.customer.isTooLight() ? .black : .white
    }

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundColor
                    .ignoresSafeArea()

                VStack(spacing: 32) {
                    Spacer()

                    brandImage
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 220, maxHeight: 120)
                        .accessibilityHidden(true)

                    Spacer()

                    Button {
                        model.logIn()
                    } label: {
                        Group {
                            if model.isActive {
                                ProgressView()
                                    .tint(backgroundColor)
                            } else {
                                Text(NSLocalizedString("_log_in_", value: "Log in", comment: ""))
                                    .font(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .foregroundStyle(backgroundColor)
                    .background(foregroundColor, in: RoundedRectangle(cornerRadius: 12))
                    .disabled(model.isActive)
                    .accessibilityIdentifier("xeniaLogIn")
                    .padding(.horizontal, 32)
                    .padding(.bottom, 48)
                }
                .frame(maxWidth: 500)
            }
            .toolbar {
                if let onCancel {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(NSLocalizedString("_cancel_", comment: "")) {
                            model.cancel()
                            onCancel()
                        }
                        .foregroundStyle(foregroundColor)
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .fullScreenCover(isPresented: Binding(get: { model.loginPage != nil }, set: { isPresented in
            if !isPresented {
                model.cancel()
            }
        })) {
            if let loginPage = model.loginPage {
                NavigationStack {
                    XeniaRestrictedLoginWebView(url: loginPage, model: model)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle(loginPage.host ?? "")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button {
                                    model.cancel()
                                } label: {
                                    Image(systemName: "xmark")
                                }
                                .accessibilityLabel(NSLocalizedString("_close_", comment: ""))
                            }
                        }
                }
            }
        }
        .alert(NSLocalizedString("_error_", comment: ""), isPresented: $model.isPresentingAlert) {
            Button(NSLocalizedString("_ok_", comment: ""), role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

///
/// The login page in a non-persistent `WKWebView`. Every navigation goes through
/// ``XeniaRestrictedLoginModel/decision(for:isMainFrame:callbackScheme:policy:)``; new windows are never opened.
///
struct XeniaRestrictedLoginWebView: UIViewRepresentable {
    let url: URL
    let model: XeniaRestrictedLoginModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        // Appended to the user agent of WebKit, which the server recognises as a browser (XEN-632).
        configuration.applicationNameForUserAgent = XeniaRestrictedLoginModel.applicationNameForUserAgent(NCBrandOptions.shared.brand)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        context.coordinator.load(url, in: webView)

        return webView
    }

    /// The address changes when a lost login flow is replaced by a new one.
    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.load(url, in: webView)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let model: XeniaRestrictedLoginModel

        /// The login page which was loaded last.
        private var loadedURL: URL?

        init(model: XeniaRestrictedLoginModel) {
            self.model = model
        }

        func load(_ url: URL, in webView: WKWebView) {
            // SwiftUI updates the view for unrelated reasons too. Loading again would throw away what the user is doing.
            guard url != loadedURL else { return }

            loadedURL = url

            var request = URLRequest(url: url)
            request.setValue("true", forHTTPHeaderField: "OCS-APIRequest")
            request.setValue(Locale.preferredLanguages.first ?? "en", forHTTPHeaderField: "Accept-Language")
            webView.load(request)
        }

        /// Redirects do not count, only the page they end on.
        @objc(webView:decidePolicyForNavigationResponse:decisionHandler:)
        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void) {
            guard model.hasLeftFlow(navigationResponse.response.url, isMainFrame: navigationResponse.isForMainFrame) else {
                decisionHandler(.allow)
                return
            }

            decisionHandler(.cancel)
            model.restartLoginFlow()
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let url = navigationAction.request.url

            switch XeniaRestrictedLoginModel.decision(for: url, isMainFrame: navigationAction.targetFrame?.isMainFrame, callbackScheme: model.callbackScheme, policy: model.policy) {
            case .allow:
                decisionHandler(.allow)
            case .cancel:
                nkLog(debug: "Xenia login web view blocked navigation to \(url?.absoluteString ?? "nil")")
                decisionHandler(.cancel)
            case .callback(let callbackURL):
                decisionHandler(.cancel)
                model.handleCallback(callbackURL)
            }
        }

        /// A redirect is a new main frame load as well, so it is checked against the same rules.
        func webView(_ webView: WKWebView, didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
            guard let url = webView.url else { return }

            switch XeniaRestrictedLoginModel.decision(for: url, isMainFrame: true, callbackScheme: model.callbackScheme, policy: model.policy) {
            case .allow:
                break
            case .cancel:
                nkLog(debug: "Xenia login web view stopped redirect to \(url.absoluteString)")
                webView.stopLoading()
            case .callback(let callbackURL):
                webView.stopLoading()
                model.handleCallback(callbackURL)
            }
        }

        /// `target="_blank"` and `window.open` are never opened.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            nkLog(debug: "Xenia login web view blocked new window for \(navigationAction.request.url?.absoluteString ?? "nil")")
            return nil
        }
    }
}
