import AppKit
import Domain
import Ports

public struct BrowserTabs: Tabs {
    private struct Browser {
        let name: String
        let id: String
        /// 見ないウィンドウを除く条件、題名の呼び方、選び方は、ブラウザごとに違う
        let windowFilter: String
        let title: String
        let currentIndex: String
        let select: String
    }

    private let browsers = [
        Browser(
            name: "Chrome", id: "com.google.Chrome", windowFilter: "mode of w is not \"incognito\"",
            title: "title", currentIndex: "active tab index of w", select: "set active tab index of w to n"),
        Browser(
            name: "Safari", id: "com.apple.Safari", windowFilter: "true",
            title: "name", currentIndex: "index of current tab of w", select: "set current tab of w to tab n of w"),
    ]

    public init() {}

    public func list(in browser: String?) -> TabList {
        let targets = running(browser)
        if targets.isEmpty { return .notRunning }

        var found: [Tab] = []
        var problem: TabList?
        for target in targets {
            switch AppleScript.run(Self.listScript(target)) {
            case .answer(let answer): found += answer.items.flatMap { Self.tabs($0, in: target.name) }
            case .notAllowed: problem = .notAllowed
            case .failed(let code): problem = .failed(code)
            }
        }
        // 片方のブラウザだけ調べられなかった時は、調べられた分を使う
        if found.isEmpty, let problem { return problem }
        return .found(found)
    }

    public func current(in browser: String?) -> TabList {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard let target = running(browser).first(where: { browser != nil || $0.id == front }) else { return .notRunning }
        switch AppleScript.run(Self.currentScript(target)) {
        case .notAllowed: return .notAllowed
        case .failed(let code): return .failed(code)
        case .answer(let answer):
            let parts = answer.items.map(\.stringValue)
            guard parts.count == 4, let window = parts[0], let index = parts[1].flatMap({ Int($0) }),
                  let title = parts[2], let url = parts[3]
            else { return .found([]) }
            return .found([Tab(browser: target.name, window: window, index: index, title: title, url: url)])
        }
    }

    public func focus(_ tab: Tab) -> TabResult {
        change(tab) { browser in
            """
            \(browser.select)
                        set index of w to 1
                        activate
            """
        }
    }

    public func close(_ tab: Tab) -> TabResult { change(tab) { _ in Self.closeAction(tab) } }

    private func change(_ tab: Tab, _ action: (Browser) -> String) -> TabResult {
        guard let browser = browsers.first(where: { $0.name == tab.browser }) else { return .failed(0) }
        switch AppleScript.run(Self.script(tab, browser, action(browser))) {
        case .notAllowed: return .notAllowed
        case .failed(let code): return .failed(code)
        case .answer(let answer):
            switch answer.stringValue {
            case "done": return .done
            case "open": return .stillOpen
            default: return .changed
            }
        }
    }

    /// 動いていないブラウザに頼むと起動してしまうので、先に確かめる
    private func running(_ browser: String?) -> [Browser] {
        browsers.filter { target in
            (browser.map { $0.lowercased().contains(target.name.lowercased()) } ?? true)
                && !NSRunningApplication.runningApplications(withBundleIdentifier: target.id).isEmpty
        }
    }

    private static func listScript(_ browser: Browser) -> String {
        """
        tell application id "\(browser.id)"
            set found to {}
            repeat with i from 1 to count of windows
                try
                    set w to window i
                    if \(browser.windowFilter) then
                        set windowID to (id of w) as text
                        set tabTitles to \(browser.title) of tabs of w
                        set tabURLs to URL of tabs of w
                        set end of found to {windowID, tabTitles, tabURLs}
                    end if
                on error number code
                    -- タブを持たないウィンドウは飛ばす。許可がない時だけ伝える
                    if code is -1743 then error number code
                end try
            end repeat
            return found
        end tell
        """
    }

    private static func currentScript(_ browser: Browser) -> String {
        """
        tell application id "\(browser.id)"
            if (count of windows) is 0 then return ""
            set w to window 1
            if not (\(browser.windowFilter)) then return ""
            set n to \(browser.currentIndex)
            return {(id of w) as text, n as text, \(browser.title) of tab n of w, URL of tab n of w}
        end tell
        """
    }

    /// 見つけた時と同じ窓・同じ位置・同じURLの時だけ、action を動かす
    private static func script(_ tab: Tab, _ browser: Browser, _ action: String) -> String {
        """
        tell application id "\(browser.id)"
            repeat with i from 1 to count of windows
                set w to window i
                if ((id of w) as text) is \(AppleScript.literal(tab.window)) then
                    set n to \(tab.index)
                    set total to count of tabs of w
                    if total < n then return "changed"
                    if (URL of tab n of w) is not \(AppleScript.literal(tab.url)) then return "changed"
                    \(action)
                    return "done"
                end if
            end repeat
            return "changed"
        end tell
        """
    }

    /// 閉じたあと、同じ窓のタブが減ったかを見る。最後の1つなら窓ごと消える
    private static func closeAction(_ tab: Tab) -> String {
        """
        close tab n of w
                    delay 0.5
                    repeat with k from 1 to count of windows
                        try
                            set oneWindow to window k
                            if ((id of oneWindow) as text) is \(AppleScript.literal(tab.window)) then
                                if (count of tabs of oneWindow) ≥ total then return "open"
                            end if
                        end try
                    end repeat
        """
    }

    private static func tabs(_ window: NSAppleEventDescriptor, in browser: String) -> [Tab] {
        guard window.numberOfItems == 3, let id = window.atIndex(1)?.stringValue,
              let titles = window.atIndex(2)?.items, let urls = window.atIndex(3)?.items, titles.count == urls.count
        else { return [] }
        return zip(titles, urls).enumerated().compactMap { offset, pair in
            guard let title = pair.0.stringValue, let url = pair.1.stringValue else { return nil }
            return Tab(browser: browser, window: id, index: offset + 1, title: title, url: url)
        }
    }
}
