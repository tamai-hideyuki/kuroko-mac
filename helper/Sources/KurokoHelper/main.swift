// 部品を組み合わせて、メニューバーに常駐する。
import Adapters
import AppKit
import Domain
import UseCases

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var stopItem: NSMenuItem?
    private var reviewItem: NSMenuItem?
    private var stopKey: StopKey?
    private var server: SocketServer?
    private let spaces = KeySpaceSwitcher()
    private let copies = CopyWatcher()
    private let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/kuroko")
    private lazy var stop = StopFile(file: folder.appendingPathComponent("stopped"))
    private lazy var knownHosts = folder.appendingPathComponent("known-hosts.txt")
    private lazy var watch = ConfigWatch(
        claudeConfig: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/claude_desktop_config.json"),
        knownHosts: knownHosts, baseline: folder.appendingPathComponent("baseline.json"))
    private lazy var approver = WindowApprover(
        path: folder.appendingPathComponent("window.sock").path, trusts: { WindowCheck().isOurs($0) }, fallback: AlertApprover())
    private lazy var log = FileActionLog(file: folder.appendingPathComponent("actions.jsonl"))

    func applicationDidFinishLaunching(_ notification: Notification) {
        let key = StopKey { [weak self] in self?.stopAll() }
        stopKey = key
        let keyWorks = key.register()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        stopItem = menu.addItem(withTitle: "", action: #selector(toggleStop), keyEquivalent: "")
        stopItem?.target = self
        reviewItem = menu.addItem(withTitle: "変わった部品を確かめる", action: #selector(review), keyEquivalent: "")
        reviewItem?.target = self
        menu.addItem(withTitle: keyWorks ? "停止キー：\(StopKey.name)" : "停止キーを使えません（ほかのアプリと重なっているかもしれません）", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let ask = menu.addItem(withTitle: "キー操作の許可を求める", action: #selector(askPermission), keyEquivalent: "")
        ask.target = self
        menu.addItem(withTitle: "kurokoを終了", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        item.menu = menu
        statusItem = item
        stop.onChange = { [weak self] in self?.showState() }
        watch.onChange = { [weak self] in self?.showState() }
        showState()
        copies.start()

        do {
            server = try startServer()
        } catch {
            let alert = NSAlert()
            alert.messageText = "kurokoを始められませんでした"
            alert.informativeText = String(describing: error)
            alert.runModal()
            NSApp.terminate(nil)
        }
        review()
    }

    /// 停止キーは止めるだけ。慌てて2回押しても解除されないよう、解除はメニューからにする
    private func stopAll() {
        stop.stop()
        AlertApprover.dismiss()
        approver.dismiss()
        try? log.write(tool: "kill_switch", target: nil, event: "stopped")
    }

    @objc private func toggleStop() {
        guard stop.isStopped() else { return stopAll() }
        stop.release()
        try? log.write(tool: "kill_switch", target: nil, event: "released")
    }

    /// 変わったものを本人に見せ、OKなら今の状態を控えにする
    @objc private func review() {
        let shown = watch.snapshot()
        let names = watch.changes(in: shown)
        if names.isEmpty { return }
        let approved = AlertApprover().ask(Question(
            title: "kurokoの部品が、前に確かめた時と変わっているよ。自分で変えた？",
            body: names.joined(separator: "\n"),
            note: "git pull や npm install をした後や、初めての時は、OKで大丈夫です。心当たりがなければ「やめる」を押してください。OKを押すまで、頼みは全部断ります。"), secondsLeft: { .infinity })
        guard approved else { return }
        watch.accept(shown)
        try? log.write(tool: "config_tamper_watch", target: nil, event: "accepted")
    }

    private func showState() {
        let stopped = stop.isStopped()
        statusItem?.button?.title = stopped ? "停" : watch.isChanged ? "変" : "黒"
        stopItem?.title = stopped ? "停止を解除する" : "全部止める"
        reviewItem?.isHidden = !watch.isChanged
    }

    @objc private func askPermission() { spaces.askPermission() }

    private func startServer() throws -> SocketServer {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])

        let denylist = ReadDenylist(bundleIDs: ["md.obsidian", "org.jkiss.dbeaver.core.product"])
        let notes = NotesApp()
        let executor = ExecuteTool(
            catalog: toolCatalog,
            operations: [
                FrontmostGet(frontmost: WorkspaceFrontmostApp(), denylist: denylist),
                AppOpen(installed: ApplicationFolders(), opener: OpenCommand()),
                AppQuit(running: WorkspaceApps()),
                SpaceSwitch(switcher: spaces),
                NoteCreate(notes: notes),
                NoteAppend(notes: notes),
                NoteSearch(notes: notes),
                NoteRead(notes: notes),
                NoteEdit(notes: notes),
                NoteDelete(notes: notes),
                NoteFolderOpen(notes: notes),
                NoteOpen(notes: notes),
                BrowserOpenURL(
                    opener: OpenCommand(), known: KnownHostsFile(file: knownHosts, onAdd: { [watch] in watch.acceptKnownHosts() })),
                BrowserSearch(opener: OpenCommand()),
                FocusTab(tabs: BrowserTabs()),
                CloseTab(tabs: BrowserTabs()),
                StopAll(stop: stop),
                NetworkSpeed(meter: NetworkQualityCommand(), stop: stop),
                ActionLogRead(reader: log),
                ClipboardToNote(clipboard: copies, notes: notes),
            ],
            stop: stop,
            integrity: watch,
            lock: SessionScreenLock(),
            approver: approver,
            log: log
        )
        let server = SocketServer(
            path: folder.appendingPathComponent("helper.sock").path,
            identify: { CallerCheck().identify($0) },
            handle: { executor.execute($0, $1, from: $2, secondsLeft: $3) }
        )
        try server.start()
        approver.start()
        return server
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
