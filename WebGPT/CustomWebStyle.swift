import Foundation

/// 注入到网页中的保守型 CSS。
///
/// 这里故意不依赖 ChatGPT 经常变化的 class 名，避免网页更新后整体布局损坏。
/// 你可以在 css 字符串末尾继续添加自己的规则。
enum CustomWebStyle {
    static let css = """
    :root {
      -webkit-tap-highlight-color: transparent;
    }

    html {
      -webkit-text-size-adjust: 100%;
      text-size-adjust: 100%;
    }

    button,
    a,
    [role="button"],
    input,
    textarea,
    select,
    summary,
    label {
      touch-action: manipulation !important;
    }

    /*
     * 在这里添加你自己的 CSS。
     * 不建议直接使用 ChatGPT 的随机 class 名，因为网页更新后很容易失效。
     *
     * 示例（默认关闭）：
     * body { font-size: 17px !important; }
     */
    """

    static var injectionJavaScript: String {
        let encoded = (try? JSONEncoder().encode(css)) ?? Data("\"\"".utf8)
        let cssLiteral = String(data: encoded, encoding: .utf8) ?? "\"\""

        return """
        (() => {
          const styleID = "webgpt-custom-style-v2";
          const css = \(cssLiteral);

          const installStyle = () => {
            let style = document.getElementById(styleID);
            if (!style) {
              style = document.createElement("style");
              style.id = styleID;
              (document.head || document.documentElement).appendChild(style);
            }
            if (style.textContent !== css) {
              style.textContent = css;
            }
          };

          installStyle();
          if (document.readyState === "loading") {
            document.addEventListener("DOMContentLoaded", installStyle, { once: true });
          }
        })();
        """
    }
}
