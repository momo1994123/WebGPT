import Foundation

/// App 的基础配置。
/// GitHub Actions 会在编译前把 Info.plist 中的 StartURL 改成你输入的网址。
enum AppConfig {
    /// 调试开关。正常使用保持 false，不影响网页性能。
    static let enableWebInspector = false

    static var startURL: URL {
        let fallback = "https://muse.ai/"
        let value = Bundle.main.object(forInfoDictionaryKey: "StartURL") as? String ?? fallback

        guard let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return URL(string: fallback)!
        }
        return url
    }

    /// false：所有 http/https 链接继续在 App 内打开，登录兼容性更好。
    /// true：非内部域名会跳到 Safari。
    static let openExternalHTTPLinksInSafari = false

    /// 当上面的开关设为 true 时，这些域名仍留在 App 内。
    static let internalDomainSuffixes: Set<String> = [
        "muse.ai",
        "meta.ai",
        "meta.com",
        "facebook.com",
        "fbcdn.net",
        "instagram.com",
        "auth0.com",
        "google.com",
        "googleusercontent.com",
        "gstatic.com",
        "apple.com",
        "microsoftonline.com",
        "live.com"
    ]

    static func isInternal(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return true }
        return internalDomainSuffixes.contains { suffix in
            host == suffix || host.hasSuffix(".\(suffix)")
        }
    }
}
