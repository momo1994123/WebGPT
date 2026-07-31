# WebGPT

WebGPT 是一个面向 iPhone 和 iPad 的极简 `WKWebView` 网页壳，默认打开
`https://chatgpt.com/`。项目使用 SwiftUI 承载 WebKit，通过 GitHub Actions 生成可由
TrollStore 安装的未签名 IPA；不包含 OpenAI API Key，也不代理或保存用户的聊天内容。

> [!IMPORTANT]
> WebGPT 是社区维护的非官方项目，不是 OpenAI 产品，也未获得 OpenAI 的认可、赞助或
> 授权。OpenAI、ChatGPT 及相关名称和标识是其各自权利人的商标。

## 功能

- 持久化 Cookie、站点数据和登录状态
- 左右滑动返回与前进
- 将 `target="_blank"` 链接留在当前 WebView
- 支持网页文件选择、相机、相册与麦克风权限
- iOS 14.5 及以上支持下载，并调用系统分享/存储面板
- 将 `tel:`、`mailto:` 和其他系统 URL Scheme 交给 iOS 处理
- 注入不依赖站点随机 class 名的轻量触摸优化 CSS
- 提供浅色与深色 App Icon
- 使用 GitHub Actions 云端生成未签名 IPA

## 架构

```text
WebGPTApp
  └─ WebViewContainer.makeUIView
       ├─ AppConfig.startURL       读取并校验 Info.plist / StartURL
       ├─ WKWebViewConfiguration  持久数据、JavaScript、媒体策略
       ├─ CustomWebStyle          document-start CSS 注入
       └─ Coordinator
            ├─ WKNavigationDelegate  导航、外部 Scheme、下载判定
            ├─ WKUIDelegate          新窗口、JS 对话框、媒体权限
            └─ DownloadHandler       临时文件、完成回调、系统分享
```

运行时唯一的远程边界是用户配置的网页地址及其后续请求。项目没有后端、数据库、模型或
OpenAI API 调用；账号、Cookie 和网页数据由系统 `WKWebsiteDataStore.default()` 保存在设备
本地，网络内容由目标站点直接提供。

## 云端构建 IPA

1. Fork 本仓库，或把代码上传到自己的 GitHub 仓库。
2. 打开仓库的 **Actions** 页面。
3. 选择 **Build unsigned IPA for TrollStore**，点击 **Run workflow**。
4. 填写：
   - `start_url`：有效的 HTTPS 地址，例如 `https://chatgpt.com/`
   - `app_name`：桌面显示名称，默认 `WebGPT`
   - `bundle_id`：例如 `com.local.webgpt`
5. 构建完成后，从该次运行的 **Artifacts** 下载 `TrollStore-IPA`。
6. 解压 ZIP，将 `.ipa` 传到设备并使用 TrollStore 安装。

未签名 IPA 只面向 TrollStore 等明确支持此安装方式的环境，普通 iPhone 不能直接安装。

## 本地开发

要求：macOS、Xcode 16 或更新版本、[XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```bash
brew install xcodegen
xcodegen generate
open WebGPT.xcodeproj
```

本地真机安装仍需按 Apple 的签名规则配置开发团队和 Bundle ID。`project.yml` 默认关闭代码
签名，是为了让 GitHub Actions 可以打包 TrollStore 所需的未签名构建。

## 配置

默认网址在 `WebGPT/Info.plist` 的 `StartURL`。GitHub Actions 会在构建前通过
`scripts/configure.py` 写入工作流输入，并强制要求 HTTPS。

链接行为在 `WebGPT/AppConfig.swift` 中配置：

```swift
static let openExternalHTTPLinksInSafari = false
```

- `false`：HTTP/HTTPS 链接继续在 App 内打开，嵌入式登录流程通常更连贯。
- `true`：不在 `internalDomainSuffixes` 中的网页转交 Safari。

自定义样式集中在 `WebGPT/CustomWebStyle.swift`。建议只使用稳定的 HTML 元素或语义属性，
不要依赖目标网站经常变化的随机 class 名。

## 隐私与安全边界

- App 允许 JavaScript，并使用持久化网站数据；登录态与浏览数据由 WKWebView 保存在本机。
- 相机和麦克风仍由 iOS 按网页来源询问用户，代码不会静默授权。
- `start_url` 决定 App 信任并显示的站点。Fork 后只应配置你信任的 HTTPS 地址。
- App 不拦截、上传或转发网页请求，但目标站点本身的隐私政策仍然适用。
- 开源仓库中不应提交证书、Provisioning Profile、账号 Cookie 或任何访问令牌。

## 已知限制

- 这是网页壳，不是原生聊天客户端；网页更新可能改变可用性和交互表现。
- Google、Apple、Microsoft 等提供方可能限制嵌入式 WebView 登录。
- iOS 14.0–14.4 可以运行，但 `WKDownload` 下载处理要求 iOS 14.5 及以上。
- 深色主屏幕图标由 iOS 18 及以上系统支持；旧系统使用浅色默认图标。
- 构建成功不等于已完成真机兼容性验收，最终效果取决于 iOS、WebKit、目标站点和安装环境。

## 许可证

源代码使用 [MIT License](LICENSE)。项目中出现的第三方名称、商标和标识不因该许可证而
获得授权，其权利仍归各自权利人所有。
