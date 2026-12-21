// SPDX-FileCopyrightText: Nextcloud GmbH
// SPDX-FileCopyrightText: 2017 Marino Faggiana
// SPDX-License-Identifier: GPL-3.0-or-later

import UIKit
import NextcloudKit

let userAgent: String = {
    let appVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as! String
    // Original Nextcloud useragent "Mozilla/5.0 (iOS) Nextcloud-iOS/\(appVersion)-Nextcloud"
    let suffixBrand = NCBrandOptions.shared.brandUserAgent.isEmpty ? "" : "-\(NCBrandOptions.shared.brandUserAgent)"
    return "Mozilla/5.0 (iOS) Nextcloud-iOS/\(appVersion)\(suffixBrand)"
}()

 /*
 Codename Matheria

 Matheria represents a pivotal step forward in the evolution of our software. This release delivers substantial architectural enhancements, increased performance, and a robust foundation for future innovations.

 The codename embodies the concept of dynamic, living matter — reflecting our vision of a platform that is not only powerful and reliable, but also capable of continuous transformation and intelligent adaptation.
 */

struct NextcloudVersion: Comparable {
    let major: Int
    let minor: Int
    let micro: Int

    init(_ major: Int, _ minor: Int = 0, _ micro: Int = 0) {
        self.major = major
        self.minor = minor
        self.micro = micro
    }

    init(_ capabilities: NKCapabilities.Capabilities) {
        self.major = capabilities.serverVersionMajor
        self.minor = capabilities.serverVersionMinor
        self.micro = capabilities.serverVersionMicro
    }

    static let v18 = NextcloudVersion(18)
    static let v20 = NextcloudVersion(20)
    static let v23 = NextcloudVersion(23)
    static let v24 = NextcloudVersion(24)
    static let v25 = NextcloudVersion(25)
    static let v26 = NextcloudVersion(26)
    static let v27 = NextcloudVersion(27)
    static let v28 = NextcloudVersion(28)
    static let v30 = NextcloudVersion(30)
    static let v31 = NextcloudVersion(31)
    static let v32 = NextcloudVersion(32)
    static let v32_0_2 = NextcloudVersion(32, 0, 2)
    static let v33 = NextcloudVersion(33)
    static let v34 = NextcloudVersion(34)
    static let v35 = NextcloudVersion(35)

    static func < (lhs: NextcloudVersion, rhs: NextcloudVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.micro) < (rhs.major, rhs.minor, rhs.micro)
    }
}

final class NCBrandOptions: @unchecked Sendable {
    static let shared = NCBrandOptions()

    var brand: String = "Xenia Files"
    var brandUserAgent: String = "Xenia"
    var textCopyrightNextcloudiOS: String = "Xenia Files for iOS %@ © 2026"
    var textCopyrightNextcloudServer: String = "Nextcloud Server %@"
    var loginBaseUrl: String = "https://portal.xeniacloud.eu"
    var pushNotificationServerProxy: String = ""
    var linkLoginHost: String = "https://xeniacloud.eu"
    var linkloginPreferredProviders: String = "https://xeniacloud.eu"
    var webLoginAutenticationProtocol: String = "nc://"                                        // example "abc://"
    // Same statement as Xenia Notes. Shown in a web view locked to this one page (XEN-382).
    var privacy: String = "https://xeniacloud.eu/privacy-statement-eu/"
    var sourceCode: String = "https://github.com/Krateos-BV/files-ios"
    var mobileconfig: String = "/remote.php/dav/provisioning/apple-provisioning.mobileconfig"
    var appStoreUrl: String = "" // TODO: set to the Xenia Files App Store URL once the app id exists

    // The login web view may only show pages on these hosts, and never the sign-up (enrollment) flow,
    // so App Review cannot reach plans or pricing from the sign-in screen (Guideline 3.1.1, XEN-382).
    // ASWebAuthenticationSession cannot be restricted, so the login always uses the in-app web view.
    var loginAllowedHosts: Set<String> = ["portal.xeniacloud.eu", "auth.xeniacloud.eu"]
    var loginBlockedPathFragments: [String] = ["enrollment"]
    var use_restricted_login_web_view: Bool = true

    var doNotAskPasscodeAtStartup: Bool = false

    // Auto Upload default folder
    var folderDefaultAutoUpload: String = "Photos"

    // Capabilities Group
    var capabilitiesGroup: String = "group.eu.xeniacloud.files"
    var capabilitiesGroupApps: String = "group.eu.xeniacloud.apps"

    // BRAND ONLY
    var use_AppConfig: Bool = false

    // Use server theming color
    var use_themingColor: Bool = true

    // XeniaCloud is a single-tenant white-label client (same call as talk-ios's XNT-59):
    // there's only ever one valid server, so the upstream marketing intro (Sign Up /
    // Host your own server, both pointing at nextcloud.com) is skipped and the login
    // screen's server field is pre-filled and locked to loginBaseUrl below.
    var disable_intro: Bool = true
    var disable_request_login_url: Bool = true
    var disable_multiaccount: Bool = false
    var disable_more_external_site: Bool = false
    var disable_openin_file: Bool = false                                                       // Don't touch me !!
    var disable_log: Bool = false
    var disable_mobileconfig: Bool = false  
<<<<<<< HEAD
    var disable_show_more_nextcloud_apps_in_settings: Bool = true
    var disable_source_code_in_settings: Bool = true                                           // XEN-382: GitHub README links to the website
=======
    var disable_show_more_nextcloud_apps_in_settings: Bool = false
    var disable_source_code_in_settings: Bool = false
    /// No registration for remote notifications and no subscription on the push proxy.
    var disable_push_notification: Bool = false
    /// Hides every way to save a file to the photo library.
    var disable_save_to_photo_library: Bool = false
    /// Hides the photo map and no longer resolves coordinates to a place name.
    var disable_map_services: Bool = false
    /// No AirPlay, no playback on an external screen, no controls on the Lock Screen.
    var disable_external_playback: Bool = false
    /// Hides "Play video from a link".
    var disable_play_from_url: Bool = false
    /// Never asks for an App Store review.
    var disable_store_review: Bool = false
    /// Never opens the system Quick Look preview: no preview of files without a viewer of their own, no image markup.
    var disable_quicklook: Bool = false
>>>>>>> upstream/master
    var enforce_passcode_lock = false
    var enforce_privacyScreenEnabled = false

    // Example: (name: "Name 1", url: "https://cloud.nextcloud.com"),(name: "Name 2", url: "https://cloud.nextcloud.com")
    var enforce_servers: [(name: String, url: String)] = []

    // Internal option behaviour
    var cleanUpDay: Int = 0 // Set default "Delete all cached files older than". Possible days value are: 0, 1, 7, 30, 90, 180, 365

    // Max request/download/upload concurrent connections per host, default is 8 (same as iOS default)
    let httpMaximumConnectionsPerHost: Int = 8
    let httpMaximumConnectionsPerHostInDownload: Int = 8
    let httpMaximumConnectionsPerHostInUpload: Int = 8

    // Max request/download/upload processes
    let numMaximumProcess: Int = 20

    // Number of failed attempts before resetting the app
    let resetAppPasscodeAttempts: Int = 10
    let passcodeSecondsFail: Int = 60

    // Info Paging
    enum NCInfoPagingTab: Int, CaseIterable {
        case activity, sharing, details
    }

    init() {
        // wrapper AppConfig
        if let configurationManaged = UserDefaults.standard.dictionary(forKey: "com.apple.configuration.managed"), use_AppConfig {
            if let str = configurationManaged[NCGlobal.shared.configuration_brand] as? String {
                brand = str
            }
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_disable_intro]) {
                disable_intro = value
            }
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_disable_multiaccount]) {
                disable_multiaccount = value
            }
<<<<<<< HEAD
            if let str = configurationManaged[NCGlobal.shared.configuration_disable_log] as? String {
                disable_log = (str as NSString).boolValue
=======
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_disable_crash_service]) {
                disable_crash_service = value
            }
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_disable_log]) {
                disable_log = value
>>>>>>> upstream/master
            }
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_disable_more_external_site]) {
                disable_more_external_site = value
            }
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_disable_openin_file]) {
                disable_openin_file = value
            }
            if let value = Self.managedBool(configurationManaged[NCGlobal.shared.configuration_enforce_passcode_lock]) {
                enforce_passcode_lock = value
            }
        }

        // Push proxy infra, not branding (same call as talk-ios's XNT-59): the backend
        // is still Nextcloud Server, so its push relay is what our server capabilities
        // advertise. Previously gated on brand == "Nextcloud"; that gate broke once the
        // brand string changed, so it's unconditional now.
        if pushNotificationServerProxy.isEmpty {
            pushNotificationServerProxy = "https://push-notifications.nextcloud.com"
            // DEBUG SERVER PUSH
            // pushNotificationServerProxy = "https://c0004.customerpush.nextcloud.com"
        }

        // The upstream UI tests (BaseUIXCTestCase.logIn) tap the intro "login" button and type
        // TestConstants.server into the server field to reach the Nextcloud container CI starts.
        // Our single-tenant lock skips the intro and disables that field, so every UI test died
        // at login (XEN-293; same call as talk-ios XEN-202). Restore upstream's login flow only
        // for UI_TESTING launches, and only under #if DEBUG: the Test action builds Debug and
        // Archive builds Release, so no shipped binary contains this escape hatch.
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("UI_TESTING") {
            loginBaseUrl = ""
            disable_intro = false
            disable_request_login_url = false
        }
        #endif
    }

    /// Reads a boolean from the managed app configuration (MDM).
    ///
    /// MDM servers send it as a Boolean or as a String such as "true", "YES" or "1", so both are accepted.
    /// Returns `nil` when the key is missing or holds another type, so the default stays.
    static func managedBool(_ value: Any?) -> Bool? {
        if let string = value as? String {
            return (string as NSString).boolValue
        }

        return value as? Bool
    }

    @objc func getUserAgent() -> String {
        return userAgent
    }

    func isServerVersion(_ capabilities: NKCapabilities.Capabilities,
                         greaterOrEqualTo version: NextcloudVersion) -> Bool {
        return NextcloudVersion(capabilities) >= version
    }
}

final class NCBrandColor: @unchecked Sendable {
    static let shared = NCBrandColor()

    // This is rewrited from customet theme, default is Nextcloud color
    // Xenia brand blue #003399, same value as talk-ios NCAppBranding brandColorHex (XEN-309).
    // Login background, File Provider UI, colour-picker default and fallback theming colour.
    let customer: UIColor = UIColor(red: 0.0 / 255.0, green: 51.0 / 255.0, blue: 153.0 / 255.0, alpha: 1.0)
    var customerText: UIColor = .white

    // INTERNAL DEFINE COLORS
    private var themingColor = ThreadSafeDictionary<String, UIColor>()
    private var themingColorElement = ThreadSafeDictionary<String, UIColor>()
    private var themingColorText = ThreadSafeDictionary<String, UIColor>()

    var userColors: [CGColor] = []
    let yellowFavorite: UIColor = UIColor(red: 0.6118, green: 0.4549, blue: 0.1451, alpha: 1.0)
    let iconImageColor: UIColor = .label
    let iconImageColor2: UIColor = .secondaryLabel
    let iconImageMultiColors: [UIColor] = [.secondaryLabel, .label]
    let textColor: UIColor = .label
    let textColor2: UIColor = .secondaryLabel

    var systemMint: UIColor {
        get {
            return UIColor(red: 0.0 / 255.0, green: 199.0 / 255.0, blue: 190.0 / 255.0, alpha: 1.0)
        }
    }

    var documentIconColor: UIColor {
        get {
            return UIColor(hex: "#49abe9")!
        }
    }

    var spreadsheetIconColor: UIColor {
        get {
            return UIColor(hex: "#9abd4e")!
        }
    }

    var presentationIconColor: UIColor {
        get {
            return UIColor(hex: "#f0965f")!
        }
    }

    init() { }

    /**
     Generate colors from the official nextcloud color.
     You can provide how many colors you want (multiplied by 3).
     if `step` = 6,
     3 colors \* 6 will result in 18 generated colors
     */
    func createUserColors() {
        func generateColors(steps: Int = 6) -> [CGColor] {
            func stepCalc(steps: Int, color1: CGColor, color2: CGColor) -> [CGFloat] {
                var step = [CGFloat](repeating: 0, count: 3)

                step[0] = (color2.components![0] - color1.components![0]) / CGFloat(steps)
                step[1] = (color2.components![1] - color1.components![1]) / CGFloat(steps)
                step[2] = (color2.components![2] - color1.components![2]) / CGFloat(steps)
                return step
            }

            func mixPalette(steps: Int, color1: CGColor, color2: CGColor) -> [CGColor] {
                var palette = [color1]
                let step = stepCalc(steps: steps, color1: color1, color2: color2)
                let c1Components = color1.components!

                for i in 1 ..< steps {
                    let r = c1Components[0] + step[0] * CGFloat(i)
                    let g = c1Components[1] + step[1] * CGFloat(i)
                    let b = c1Components[2] + step[2] * CGFloat(i)

                    palette.append(UIColor(red: r, green: g, blue: b, alpha: 1).cgColor)
                }
                return palette
            }

            let red = UIColor(red: 182 / 255, green: 70 / 255, blue: 157 / 255, alpha: 1).cgColor
            let yellow = UIColor(red: 221 / 255, green: 203 / 255, blue: 85 / 255, alpha: 1).cgColor
            let blue = UIColor(red: 0 / 255, green: 130 / 255, blue: 201 / 255, alpha: 1).cgColor

            let palette1 = mixPalette(steps: steps, color1: red, color2: yellow)
            let palette2 = mixPalette(steps: steps, color1: yellow, color2: blue)
            let palette3 = mixPalette(steps: steps, color1: blue, color2: red)

            return palette1 + palette2 + palette3
        }

        userColors = generateColors()
    }

    @discardableResult
    func settingThemingColor(account: String, capabilities: NKCapabilities.Capabilities) -> Bool {
        let darker: CGFloat = 30    // %
        let lighter: CGFloat = 30   // %
        var colorThemingColor: UIColor?
        var colorThemingColorElement: UIColor?
        var colorThemingColorText: UIColor?

        if NCBrandOptions.shared.use_themingColor {
            let themingColor = capabilities.themingColor
            let themingColorElement = capabilities.themingColorElement
            let themingColorText = capabilities.themingColorText

            // THEMING COLOR
            if themingColor.first == "#" {
                if let color = UIColor(hex: themingColor) {
                    colorThemingColor = color
                } else {
                    colorThemingColor = customer
                }
            } else {
                colorThemingColor = customer
            }

            // THEMING COLOR ELEMENT (control isTooLight / isTooDark)
            if themingColorElement.first == "#" {
                if let color = UIColor(hex: themingColorElement) {
                    if color.isTooLight() {
                        if let color = color.darker(by: darker) {
                            colorThemingColorElement = color
                        }
                    } else if color.isTooDark() {
                        if let color = color.lighter(by: lighter) {
                            colorThemingColorElement = color
                        }
                    } else {
                        colorThemingColorElement = color
                    }
                } else {
                    colorThemingColorElement = customer
                }
            } else {
                colorThemingColorElement = customer
            }

            // THEMING COLOR TEXT
            if themingColorText.first == "#" {
                if let color = UIColor(hex: themingColorText) {
                    colorThemingColorText = color
                } else {
                    colorThemingColorText = .white
                }
            } else {
                colorThemingColorText = .white
            }

        } else {

            // THEMING COLOR
            colorThemingColor = customer

            // THEMING COLOR ELEMENT (control isTooLight / isTooDark)
            if self.customer.isTooLight() {
                if let color = customer.darker(by: darker) {
                    colorThemingColorElement = color
                }
            } else if customer.isTooDark() {
                if let color = customer.lighter(by: lighter) {
                    colorThemingColorElement = color
                }
            } else {
                colorThemingColorElement = customer
            }

            // THEMING COLOR TEXT
            colorThemingColorText = customerText
        }

        if self.themingColor[account] != colorThemingColor || self.themingColorElement[account] != colorThemingColorElement || self.themingColorText[account] != colorThemingColorText {
            self.themingColor[account] = colorThemingColor
            self.themingColorElement[account] = colorThemingColorElement
            self.themingColorText[account] = colorThemingColorText

            return true
        }

        return false
    }

    /*
    public func getTheming(account: String?) -> UIColor {
        if let account, let color = self.themingColor[account] {
            return color
        }
        return customer
    }
    */

    public func getElement(account: String?) -> UIColor {
        if let account, let color = self.themingColorElement[account] {
            return color
        }
        return customer
    }

    public func getText(account: String?) -> UIColor {
        if let account, let color = self.themingColorText[account] {
            return color
        }
        return .white
    }
}
