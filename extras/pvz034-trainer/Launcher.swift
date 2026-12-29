import AppKit
import CryptoKit
import UniformTypeIdentifiers

enum TrainerError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}

let gameID = "local.pvzhybrid.remake.v034"
let expectedDLL = "6ce204d5f8b8a8a67f3762c5500a5fd51810eccd8f6646f9462741c14164fddb"
let expectedPCK = "55e4bf3a396b9cef6503bcae224cdc6c3c2dd410c42547a64cdaca93b6256d94"
let dataName = "data_PlantsVsZombies_macos_arm64"
let fm = FileManager.default
func fail(_ text: String) throws { throw TrainerError.message(text) }
func digest(_ url: URL) throws -> String {
    let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
    return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
}
func validate(_ game: URL) throws -> [String: Any] {
    let plist = try Data(contentsOf: game.appendingPathComponent("Contents/Info.plist"))
    guard let info = try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any],
          info["CFBundleIdentifier"] as? String == gameID,
          info["CFBundleShortVersionString"] as? String == "0.34.0",
          info["CFBundleExecutable"] as? String == "pvzhybrid034" else {
        throw TrainerError.message("请选择之前发给你的 v0.34 Mac 原生版 .app。这个工具不适配 v0.30、Windows 版或其他修改包。")
    }
    let resources = game.appendingPathComponent("Contents/Resources")
    guard try digest(resources.appendingPathComponent(dataName + "/PlantsVsZombies.dll")) == expectedDLL else {
        throw TrainerError.message("游戏代码与已验证的 v0.34 不一致，已停止启动。原文件未修改。")
    }
    for path in ["Contents/MacOS/pvzhybrid034", "Contents/Resources/pvzhybrid034.pck"] {
        guard fm.fileExists(atPath: game.appendingPathComponent(path).path) else { throw TrainerError.message("游戏文件不完整：\(path)") }
    }
    guard try digest(resources.appendingPathComponent("pvzhybrid034.pck")) == expectedPCK else {
        throw TrainerError.message("关卡资源与已验证的 v0.34 不一致，已停止，避免套用错误的植物进度规则。")
    }
    let overrides = try String(contentsOf: resources.appendingPathComponent("override.cfg"), encoding: .utf8)
    guard overrides.contains("config/custom_user_dir_name=\"植物大战僵尸杂交版 v0.34\"") else {
        throw TrainerError.message("这个游戏使用了不同的存档位置，暂不自动启动，以免读错进度。")
    }
    return info
}

func run(_ executable: String, _ args: [String]) throws {
    let p = Process(); p.executableURL = URL(fileURLWithPath: executable); p.arguments = args
    let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
    try p.run(); let output = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    if p.terminationStatus != 0 { throw TrainerError.message(String(data: output, encoding: .utf8) ?? "操作失败") }
}
func gameRunning() -> Bool {
    if NSRunningApplication.runningApplications(withBundleIdentifier: gameID).contains(where: { !$0.isTerminated }) { return true }
    if NSRunningApplication.runningApplications(withBundleIdentifier: gameID + ".trainer").contains(where: { !$0.isTerminated }) { return true }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep"); p.arguments = ["-x", "pvzhybrid034"]
    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
    do { try p.run(); p.waitUntilExit(); return p.terminationStatus != 1 } catch { return true }
}
func cfgQuote(_ text: String) -> String { text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") }

// Builds a local runtime using the user's existing game. Never changes the original .app.
func prepareRuntime(game: URL, destination: URL, script: URL, saveName: String) throws -> URL {
    var info = try validate(game)
    let contents = destination.appendingPathComponent("Contents")
    let macos = contents.appendingPathComponent("MacOS")
    let resources = contents.appendingPathComponent("Resources")
    try fm.createDirectory(at: macos, withIntermediateDirectories: true)
    try fm.createDirectory(at: resources, withIntermediateDirectories: true)
    func replace(_ source: URL, _ target: URL, clone: Bool = false) throws {
        if (try? target.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true || fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
        if clone {
            // APFS copy-on-write clones are independent files and satisfy bundle signing.
            // A normal copy remains available on other filesystems; no downloads occur.
            do { try run("/bin/cp", ["-cR", source.path, target.path]) }
            catch {
                if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
                try fm.copyItem(at: source, to: target)
            }
        } else { try fm.copyItem(at: source, to: target) }
    }
    try replace(game.appendingPathComponent("Contents/MacOS/pvzhybrid034"), macos.appendingPathComponent("pvzhybrid034"))
    for name in [dataName, "pvzhybrid034.pck"] {
        try replace(game.appendingPathComponent("Contents/Resources/" + name), resources.appendingPathComponent(name), clone: true)
    }
    try replace(script, resources.appendingPathComponent("trainer.gd"))
    let payload = script.deletingLastPathComponent()
    let patchInfo = try JSONSerialization.jsonObject(with: Data(contentsOf: payload.appendingPathComponent("patch.json"))) as? [String: String]
    let patch = payload.appendingPathComponent("runtime-patch.dll")
    guard patchInfo?["original_sha256"] == expectedDLL,
          try digest(patch) == patchInfo?["patched_sha256"] else {
        throw TrainerError.message("关卡规则组件校验失败，请重新取得完整辅助启动器。")
    }
    try replace(patch, resources.appendingPathComponent(dataName + "/PlantsVsZombies.dll"))
    for name in ["progression.json", "review.gd"] {
        try replace(payload.appendingPathComponent(name), resources.appendingPathComponent(name))
    }
    try replace(game.appendingPathComponent("Contents/Resources/icon.icns"), resources.appendingPathComponent("icon.icns"))
    info["CFBundleIdentifier"] = gameID + ".trainer"
    info["CFBundleName"] = "杂交版 v0.34 · 辅助模式"
    info["CFBundleDisplayName"] = "杂交版 v0.34 · 辅助模式"
    try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: contents.appendingPathComponent("Info.plist"), options: .atomic)
    let config = "[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name=\"\(cfgQuote(saveName))\"\n\n[autoload]\nPVZ034Trainer=\"*\(cfgQuote(resources.appendingPathComponent("trainer.gd").path))\"\n"
    try config.write(to: resources.appendingPathComponent("override.cfg"), atomically: true, encoding: .utf8)
    let configLink = macos.appendingPathComponent("override.cfg")
    if fm.fileExists(atPath: configLink.path) || (try? configLink.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink == true { try fm.removeItem(at: configLink) }
    try fm.createSymbolicLink(atPath: configLink.path, withDestinationPath: "../Resources/override.cfg")
    try run("/usr/bin/codesign", ["--force", "--sign", "-", "--timestamp=none", destination.path])
    try run("/usr/bin/codesign", ["--verify", "--strict", destination.path])
    return macos.appendingPathComponent("pvzhybrid034")
}

func snapshotSave(source: URL, backups: URL) throws -> URL? {
    guard fm.fileExists(atPath: source.path) else { return nil }
    let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
    let target = backups.appendingPathComponent(stamp + "-" + UUID().uuidString.prefix(6))
    try fm.createDirectory(at: target, withIntermediateDirectories: true)
    try fm.copyItem(at: source, to: target.appendingPathComponent("Csharp"))
    return target
}

final class Launcher: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var selected: URL?
    var gameProcess: Process?
    var checks: [String: NSButton] = [:]
    let status = NSTextField(wrappingLabelWithString: "选择你已经下载好的 v0.34 游戏 .app。无需重下游戏。")
    let location = NSTextField(wrappingLabelWithString: "尚未选择游戏")
    let support = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/PVZ034Trainer")
    var launchButton: NSButton!
    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 780), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "杂交版 v0.34 辅助启动器 · 1.1"; window.center()
        let stack = NSStackView(); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false; window.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: window.contentView!.leadingAnchor, constant: 24), stack.trailingAnchor.constraint(equalTo: window.contentView!.trailingAnchor, constant: -24), stack.topAnchor.constraint(equalTo: window.contentView!.topAnchor, constant: 24)])
        let title = NSTextField(labelWithString: "沿用原游戏和进度"); title.font = .boldSystemFont(ofSize: 22); stack.addArrangedSubview(title)
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "首次使用请结束当前关卡并正常退出游戏。辅助开关可在游戏中随时调整。"))
        stack.addArrangedSubview(NSButton(title: "选择原来的游戏 .app…", target: self, action: #selector(choose)))
        location.textColor = .secondaryLabelColor; stack.addArrangedSubview(location)
        let rows: [(String, String, Bool)] = [
            ("sun", "满阳光／阳光不减", false), ("cooldown", "卡牌无冷却", false),
            ("progression", "开放全部关卡 + 提供此前关卡的普通植物", true),
            ("levels", "临时开放所有关卡", false), ("cards", "临时开放所有卡牌", false),
            ("collect", "解锁自动收集阳光与金币（保存到存档）", true), ("hard", "下次选关使用困难模式", false),
            ("invincible", "植物无敌", false), ("mute", "静音启动", true)]
        for (key, text, enabled) in rows {
            let button = NSButton(checkboxWithTitle: text, target: self, action: #selector(ruleChanged(_:))); button.state = enabled ? .on : .off
            button.identifier = NSUserInterfaceItemIdentifier(key)
            checks[key] = button; stack.addArrangedSubview(button)
        }
        syncRuleControls()
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "按关卡提供：仅临时补齐该冒险关卡之前的普通奖励；不预领本关或后续奖励。金卡、钻卡等保留实际获得状态。传送带、固定配卡仍按原关卡。"))
        stack.addArrangedSubview(NSTextField(wrappingLabelWithString: "进入游戏后，点「辅助 · F6」或按 F6（部分 Mac 需要 fn + F6）。还可调整金币、波次、速度、手套等原版调试功能。"))
        let row = NSStackView(); row.orientation = .horizontal; row.spacing = 10
        launchButton = NSButton(title: "启动辅助模式", target: self, action: #selector(launchGame)); launchButton.bezelStyle = .rounded
        row.addArrangedSubview(launchButton); row.addArrangedSubview(NSButton(title: "查看存档备份", target: self, action: #selector(showBackups))); stack.addArrangedSubview(row)
        status.font = .systemFont(ofSize: 12); status.textColor = .secondaryLabelColor; stack.addArrangedSubview(status)
        for view in stack.arrangedSubviews {
            view.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor).isActive = true
            if view is NSTextField { view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        }
        let sibling = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("植物大战僵尸杂交版 v0.34.app")
        if fm.fileExists(atPath: sibling.path), (try? validate(sibling)) != nil {
            selected = sibling; location.stringValue = sibling.path
            status.stringValue = "已找到同一文件夹里的 v0.34 游戏，可以直接启动。"
        } else if let path = UserDefaults.standard.string(forKey: "gamePath"), fm.fileExists(atPath: path) {
            selected = URL(fileURLWithPath: path); location.stringValue = path
        }
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    @objc func ruleChanged(_ sender: NSButton) {
        if sender.identifier?.rawValue == "progression", sender.state == .on { checks["cards"]?.state = .off }
        if sender.identifier?.rawValue == "cards", sender.state == .on { checks["progression"]?.state = .off }
        syncRuleControls()
    }
    func syncRuleControls() {
        let on = checks["progression"]?.state == .on
        if on { checks["levels"]?.state = .on; checks["cards"]?.state = .off }
        checks["levels"]?.isEnabled = !on
    }
    @objc func choose() {
        let panel = NSOpenPanel(); panel.canChooseDirectories = false; panel.canChooseFiles = true; panel.allowedContentTypes = [.applicationBundle]
        panel.message = "选择「植物大战僵尸杂交版 v0.34.app」"; panel.treatsFilePackagesAsDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            do { _ = try validate(url); selected = url; location.stringValue = url.path; UserDefaults.standard.set(url.path, forKey: "gamePath"); status.stringValue = "版本和代码校验通过。原应用会保持不变。" }
            catch { show(error) }
        }
    }
    @objc func showBackups() {
        let url = support.appendingPathComponent("Backups")
        do { try fm.createDirectory(at: url, withIntermediateDirectories: true); NSWorkspace.shared.open(url) } catch { show(error) }
    }
    @objc func launchGame() {
        guard let game = selected else { choose(); return }
        if gameProcess?.isRunning == true || gameRunning() { show(TrainerError.message("游戏正在运行。请等当前这局结束并正常退出，再启动辅助模式。不会替你关闭游戏。")); return }
        launchButton.isEnabled = false; status.stringValue = "正在备份进度并准备本地辅助运行目录…"
        do {
            _ = try validate(game)
            guard let script = Bundle.main.url(forResource: "trainer", withExtension: "gd") else { throw TrainerError.message("辅助脚本缺失，请重新解压这个小工具。") }
            let backup = try snapshotSave(source: fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/植物大战僵尸杂交版 v0.34/Csharp"), backups: support.appendingPathComponent("Backups"))
            let executable = try prepareRuntime(game: game, destination: support.appendingPathComponent("Runtime.app"), script: script, saveName: "植物大战僵尸杂交版 v0.34")
            if gameRunning() { throw TrainerError.message("检测到游戏刚刚被打开，已取消本次启动。请先正常退出它。") }
            let profile = checks.mapValues { $0.state == .on }
            let json = support.appendingPathComponent("profile.json")
            try JSONSerialization.data(withJSONObject: profile, options: [.prettyPrinted, .sortedKeys]).write(to: json, options: .atomic)
            let process = Process(); process.executableURL = executable; process.currentDirectoryURL = executable.deletingLastPathComponent()
            process.arguments = (profile["mute"] == true ? ["--audio-driver", "Dummy"] : []) + ["--", "--trainer-profile", json.path]
            let log = support.appendingPathComponent("last-launch.log"); fm.createFile(atPath: log.path, contents: nil)
            let handle = try FileHandle(forWritingTo: log); process.standardOutput = handle; process.standardError = handle
            process.terminationHandler = { [weak self] p in
                try? handle.close()
                DispatchQueue.main.async { self?.launchButton.isEnabled = true; self?.status.stringValue = p.terminationStatus == 0 ? "游戏已退出。下次仍可用此工具启动。" : "游戏进程已退出（\(p.terminationStatus)）。日志位于辅助工具数据目录；原游戏未修改。" }
            }
            try process.run(); gameProcess = process
            status.stringValue = "辅助模式已启动。" + (backup == nil ? "尚无旧存档需要备份。" : "原进度已备份。")
        } catch { launchButton.isEnabled = true; show(error) }
    }
    func show(_ error: Error) { let alert = NSAlert(); alert.messageText = "暂未启动"; alert.informativeText = error.localizedDescription; alert.runModal() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let args = CommandLine.arguments
if args.contains("--self-test") {
    do {
        let test = fm.temporaryDirectory.appendingPathComponent("pvz-trainer-test-" + UUID().uuidString)
        defer { try? fm.removeItem(at: test) }
        let source = test.appendingPathComponent("source")
        try fm.createDirectory(at: source, withIntermediateDirectories: true)
        try Data("fixture-save".utf8).write(to: source.appendingPathComponent("save.res"))
        let backup = try snapshotSave(source: source, backups: test.appendingPathComponent("Backups"))!
        try Data("modified".utf8).write(to: source.appendingPathComponent("save.res"))
        let restored = try String(contentsOf: backup.appendingPathComponent("Csharp/save.res"), encoding: .utf8)
        precondition(restored == "fixture-save")
        precondition(cfgQuote("a\"b\\c") == "a\\\"b\\\\c")
        if let index = args.firstIndex(of: "--game"), args.count > index + 1 { _ = try validate(URL(fileURLWithPath: args[index+1])) }
        print("PASS: isolated backup, configuration escaping, original game validation; no windows or audio.")
    } catch { fputs("FAIL: \(error)\n", stderr); exit(1) }
} else if let index = args.firstIndex(of: "--prepare-review"), args.count == index + 4 {
    do {
        guard let script = Bundle.main.url(forResource: "trainer", withExtension: "gd") else { throw TrainerError.message("Missing trainer.gd") }
        let executable = try prepareRuntime(game: URL(fileURLWithPath: args[index+1]), destination: URL(fileURLWithPath: args[index+2]), script: script, saveName: args[index+3])
        print(executable.path)
    } catch { fputs("FAIL: \(error)\n", stderr); exit(1) }
} else {
    let app = NSApplication.shared; let delegate = Launcher(); app.delegate = delegate; app.setActivationPolicy(.regular); app.run()
}
