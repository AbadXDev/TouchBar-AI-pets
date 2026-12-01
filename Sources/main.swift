import Cocoa
import QuartzCore

// Localización: sigue el idioma del sistema (es/en), como CutPaste.
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }
func Lf(_ key: String, _ args: CVarArg...) -> String { String(format: L(key), arguments: args) }

// TouchBar AI Pets — mascotas de IA en la Touch Bar (y en la barra de menú como respaldo).
// Mascotas: Muse, Codex (ChatGPT) y Grok Build (antes Cursor). En modo automático detecta qué IA está en uso:
// - Muse: su estado real viene de ~/Library/Application Support/TouchBarMuse/state.json
//   {"state":"idle|working|waiting|done","task":"texto","since":1234567890}
// - Codex y Grok Build: se detectan por la app abierta y al frente (heurística honesta).

// MARK: - API privada de la Touch Bar (las mismas llamadas que usan Pock / MTMR)

enum PrivateTouchBar {
    private static let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    static func setControlStripPresence(_ id: NSTouchBarItem.Identifier, _ on: Bool) {
        guard let sym = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        typealias F = @convention(c) (CFString, Bool) -> Void
        unsafeBitCast(sym, to: F.self)(id.rawValue as CFString, on)
    }

    static func showCloseBox(_ on: Bool) {
        guard let sym = dlsym(dfr, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        typealias F = @convention(c) (Bool) -> Void
        unsafeBitCast(sym, to: F.self)(on)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        let sel = NSSelectorFromString("addSystemTrayItem:")
        guard let m = class_getClassMethod(NSTouchBarItem.self, sel) else { return }
        typealias F = @convention(c) (AnyClass, Selector, NSTouchBarItem) -> Void
        unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBarItem.self, sel, item)
    }

    static func present(_ bar: NSTouchBar, trayId: NSTouchBarItem.Identifier) {
        let sel = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
        guard let m = class_getClassMethod(NSTouchBar.self, sel) else { return }
        typealias F = @convention(c) (AnyClass, Selector, NSTouchBar, NSString) -> Void
        unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBar.self, sel, bar, trayId.rawValue as NSString)
    }

    static func minimize(_ bar: NSTouchBar) {
        let sel = NSSelectorFromString("minimizeSystemModalTouchBar:")
        guard let m = class_getClassMethod(NSTouchBar.self, sel) else { return }
        typealias F = @convention(c) (AnyClass, Selector, NSTouchBar) -> Void
        unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBar.self, sel, bar)
    }
}

// MARK: - Detección de apps de IA

enum AIDetector {
    static func pet(for app: NSRunningApplication) -> Pet? {
        let bundle = (app.bundleIdentifier ?? "").lowercased()
        let name = (app.localizedName ?? "").lowercased()
        if bundle == "com.openai.chat" || bundle.contains("openai") || name.contains("chatgpt") || name.contains("codex") { return .codex }
        if bundle.contains("todesktop") || name == "cursor" || name.contains("grok build") { return .cursor }
        if bundle.contains("anthropic") || name.contains("claude") { return .claude }
        if name.contains("muse") { return .muse }
        return nil
    }

    static func runningPets() -> Set<Pet> {
        var out: Set<Pet> = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let p = pet(for: app) { out.insert(p) }
        }
        return out
    }

    static func frontmostPet() -> Pet? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return pet(for: app)
    }

    /// Bundle IDs principales de cada IA (para no activar procesos ayudantes).
    static func mainBundleIDs(for pet: Pet) -> [String] {
        switch pet {
        case .codex: return ["com.openai.codex", "com.openai.chat"]
        case .claude: return ["com.anthropic.claudefordesktop"]
        case .cursor: return ["com.todesktop.230313mzl4w4u92"]
        case .muse: return []
        }
    }

    static func activate(_ pet: Pet) {
        // Solo apps «normales» (con ventana): los ayudantes de ChatGPT/Claude
        // también coinciden por nombre, pero activarlos no trae nada al frente.
        let candidates = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && self.pet(for: $0) == pet
        }
        let mains = mainBundleIDs(for: pet)
        let sorted = candidates.sorted { a, b in
            let am = mains.contains((a.bundleIdentifier ?? "").lowercased())
            let bm = mains.contains((b.bundleIdentifier ?? "").lowercased())
            return am && !bm
        }
        if let app = sorted.first {
            app.activate(options: [.activateAllWindows])
            return
        }
        // No está abierta: lanzarla por su bundle ID.
        for id in mains {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                return
            }
        }
    }
}

// MARK: - Modelo de estado

final class StatusModel {
    static let stateURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/TouchBarMuse/state.json")
    static let doneHold: Double = 90
    static let staleWorking: Double = 45 * 60

    private(set) var pet: Pet = .muse
    private(set) var mood: Mood = .idle
    private(set) var task: String = ""
    private(set) var animStart = CACurrentMediaTime()
    private var since: Double = 0
    private var fileMood: Mood = .idle
    private var claudeFileMood: Mood = .idle
    private var claudeTask: String = ""
    private var claudeSince: Double = 0
    private var claudeSessionCount: Int = 0
    private var detailsUntil: Double = 0

    /// Mantener presionada la mascota: muestra/oculta la vista de detalles (8 s).
    func toggleDetails() {
        let now = Date().timeIntervalSince1970
        detailsUntil = now < detailsUntil ? 0 : now + 8
    }

    private func moodLabel(_ m: Mood) -> String {
        switch m {
        case .idle: return L("state.idle")
        case .working: return L("state.working")
        case .waiting: return L("state.waiting")
        case .done: return L("state.doneAlt")
        }
    }

    private func detailsLines() -> [String] {
        let now = Date().timeIntervalSince1970
        switch pet {
        case .muse:
            let elapsed = since > 0 ? " · \(Self.duration(now - since))" : ""
            return ["Muse",
                    task.isEmpty ? L("details.noTask") : task,
                    Lf("details.state", moodLabel(museMood())) + elapsed]
        case .claude:
            if let lines = claudeStatusLines() { return lines }
            let elapsed = claudeSince > 0 ? " · \(Self.duration(now - claudeSince))" : ""
            return ["Claude",
                    claudeSessionCount > 0 ? Lf("details.sessions", claudeSessionCount) : L("details.appOpen"),
                    claudeTask.isEmpty ? Lf("details.state", moodLabel(claudeFileMood)) : "\(claudeTask)\(elapsed)"]
        case .codex, .cursor:
            let front = AIDetector.frontmostPet() == pet
            return [pet.displayName, L("details.appOpen"), front ? L("details.front") : L("details.background")]
        }
    }

    /// Si está instalada la integración de Claude Code, muestra modelo, contexto y límites.
    private func claudeStatusLines() -> [String]? {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/claudebar/status.json")
        guard let data = try? Data(contentsOf: url),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        func num(_ keys: [String], in dict: [String: Any]) -> Double? {
            for k in keys { if let v = (dict[k] as? NSNumber)?.doubleValue { return v } }
            return nil
        }
        var modelName = "Claude"
        if let m = obj["model"] as? String { modelName = m }
        if let m = obj["model"] as? [String: Any], let d = m["display_name"] as? String { modelName = d }
        if let eff = (obj["effort"] as? [String: Any])?["level"] as? String, !eff.isEmpty {
            modelName += " · " + eff.prefix(1).uppercased() + eff.dropFirst()
        }
        var lines = [modelName]
        let cw = obj["context_window"] as? [String: Any] ?? [:]
        let ctx = num(["used_percentage"], in: cw)
            ?? num(["context_used_percent", "used_percentage", "context_percentage", "context_percent"], in: obj)
        if let used = num(["total_input_tokens"], in: cw), let size = num(["context_window_size"], in: cw), size > 0 {
            let pctTxt = ctx.map { " (\(Int($0.rounded()))%)" } ?? ""
            lines.append(Lf("details.context", Int(used / 1000), Int(size / 1000), pctTxt))
        } else if let ctx {
            lines.append(Lf("details.contextUsed", Int(ctx.rounded())))
        }
        if let out = num(["total_output_tokens"], in: cw), out >= 1000, lines.count > 1 {
            lines[1] += Lf("details.written", Int(out / 1000))
        }
        var limits: [String] = []
        let rl = obj["rate_limits"] as? [String: Any] ?? obj
        for (key, label) in [("five_hour", "5 h"), ("seven_day", L("details.days7"))] {
            if let d = rl[key] as? [String: Any], let v = num(["used_percentage"], in: d) {
                limits.append("\(label): \(Int(v.rounded()))%")
            }
        }
        if !limits.isEmpty { lines.append(Lf("details.limits", limits.joined(separator: " · "))) }
        var sessionName = (obj["session_name"] as? String) ?? ""
        if sessionName.isEmpty, let ws = obj["workspace"] as? [String: Any],
           let dir = (ws["project_dir"] as? String) ?? (ws["current_dir"] as? String) {
            sessionName = (dir as NSString).lastPathComponent
        }
        if !sessionName.isEmpty {
            var s = Lf("details.session", sessionName)
            if let ms = num(["total_duration_ms"], in: obj["cost"] as? [String: Any] ?? [:]) {
                s += " · " + Self.duration(ms / 1000)
            }
            lines.append(s)
        }
        return lines.count > 1 ? lines : nil
    }
    private var lastPoll = 0.0
    private var lastFileStamp: Double = -1
    private var preview: (pet: Pet, mood: Mood, until: Double)?
    private var lastFrontmostPet: Pet?
    var onChange: ((Pet, Mood) -> Void)?

    /// "auto" o el rawValue de una mascota fija.
    var petMode: String {
        get { UserDefaults.standard.string(forKey: "petMode") ?? "auto" }
        set { UserDefaults.standard.set(newValue, forKey: "petMode"); lastPoll = 0; tick() }
    }

    func tick() {
        let now = CACurrentMediaTime()
        guard now - lastPoll >= 0.4 else { return }
        lastPoll = now
        readStateFile()
        readClaudeSessions()
        if let fp = AIDetector.frontmostPet() { lastFrontmostPet = fp }
        var (p, m) = compute()
        if let pv = preview {
            if now < pv.until { p = pv.pet; m = pv.mood } else { preview = nil }
        }
        set(pet: p, mood: m)
    }

    private func museMood() -> Mood {
        let now = Date().timeIntervalSince1970
        switch fileMood {
        case .done:    return now - since < Self.doneHold ? .done : .idle
        case .working: return now - since < Self.staleWorking ? .working : .idle
        default:       return fileMood
        }
    }

    private func realMood(for pet: Pet) -> Mood {
        switch pet {
        case .muse: return museMood()
        case .claude: return claudeFileMood
        default: return heuristicMood(for: pet)
        }
    }

    private func compute() -> (Pet, Mood) {
        if petMode != "auto", let fixed = Pet(rawValue: petMode) {
            return (fixed, realMood(for: fixed))
        }
        // Automático: la IA que esté esperando o trabajando manda (Muse y Claude tienen estado real).
        let mm = museMood(), cm = claudeFileMood
        if mm == .waiting { return (.muse, mm) }
        if cm == .waiting { return (.claude, cm) }
        if mm == .working { return (.muse, mm) }
        if cm == .working { return (.claude, cm) }
        if mm == .done { return (.muse, mm) }
        if cm == .done { return (.claude, cm) }
        if let fp = AIDetector.frontmostPet() {
            return (fp, realMood(for: fp) == .idle && fp != .muse && fp != .claude ? .working : realMood(for: fp))
        }
        let running = AIDetector.runningPets()
        if let last = lastFrontmostPet, running.contains(last) {
            return (last, realMood(for: last))
        }
        return (.muse, mm)
    }

    /// Lee las sesiones de Claude Code que escriben los hooks de la integración de este repo
    /// (~/.claude/claudebar/sessions), si están instalados. Formato por archivo:
    /// "estado desde inicioTrabajo actualizado herramienta".
    private func readClaudeSessions() {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/claudebar/sessions")
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else {
            claudeFileMood = .idle; claudeTask = ""; return
        }
        let now = Date().timeIntervalSince1970
        var best: (mood: Mood, updated: Double, tool: String, since: Double)?
        var count = 0
        for f in files where !f.hasPrefix(".") {
            guard let s = try? String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8) else { continue }
            let parts = s.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ", maxSplits: 4).map(String.init)
            guard parts.count >= 4, let since = Double(parts[1]), let updated = Double(parts[3]) else { continue }
            if now - updated > 12 * 3600 { continue }
            count += 1
            var m: Mood = .idle
            switch parts[0] {
            case "waiting": m = .waiting
            case "working": m = now - updated < 20 * 60 ? .working : .idle
            case "done": m = now - since < 60 ? .done : .idle
            default: m = .idle
            }
            let tool = parts.count > 4 ? parts[4] : ""
            if best == nil || updated > best!.updated { best = (m, updated, tool, since) }
        }
        claudeSessionCount = count
        if let b = best {
            claudeFileMood = b.mood
            claudeSince = b.since
            claudeTask = Self.toolLabel(b.tool)
        } else {
            claudeFileMood = .idle; claudeTask = ""
        }
    }

    static func toolLabel(_ tool: String) -> String {
        switch tool {
        case "": return L("tool.thinking")
        case "Bash", "BashOutput", "KillShell": return L("tool.command")
        case "Edit", "MultiEdit", "Write", "NotebookEdit": return L("tool.edit")
        case "Read": return L("tool.read")
        case "Grep", "Glob", "LS": return L("tool.search")
        case "WebFetch", "WebSearch": return L("tool.web")
        case "Task", "Agent": return L("tool.agent")
        case "TodoWrite": return L("tool.plan")
        default: return tool.hasPrefix("mcp__") ? L("tool.tool") : tool
        }
    }

    private func heuristicMood(for pet: Pet) -> Mood {
        AIDetector.frontmostPet() == pet ? .working : .idle
    }

    private func readStateFile() {
        let path = Self.stateURL.path
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        let stamp = (attrs?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? -1
        guard stamp != lastFileStamp else { return }
        lastFileStamp = stamp
        guard let data = try? Data(contentsOf: Self.stateURL),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        if let s = obj["state"] as? String, let m = Mood(rawValue: s) { fileMood = m }
        task = (obj["task"] as? String) ?? ""
        since = (obj["since"] as? NSNumber)?.doubleValue ?? Date().timeIntervalSince1970
    }

    private func set(pet p: Pet, mood m: Mood) {
        guard p != pet || m != mood else { return }
        pet = p; mood = m
        animStart = CACurrentMediaTime()
        onChange?(p, m)
    }

    func startPreview(pet: Pet, mood: Mood) {
        preview = (pet, mood, CACurrentMediaTime() + 12)
        self.pet = pet == .muse ? .codex : .muse   // fuerza el cambio para reiniciar la animación
        lastPoll = 0
        tick()
    }

    func scene() -> Scene {
        let t = CACurrentMediaTime() - animStart
        let now = Date().timeIntervalSince1970
        let name = pet.displayName
        if now < detailsUntil {
            return Scene(pet: pet, mood: mood, t: t, title: "", subtitle: "", details: detailsLines())
        }
        switch mood {
        case .idle:
            return Scene(pet: pet, mood: .idle, t: t, title: L("state.idle"), subtitle: Lf("scene.waiting", name))
        case .waiting:
            return Scene(pet: pet, mood: .waiting, t: t, title: L("state.waiting"),
                         subtitle: task.isEmpty ? Lf("scene.waitingReply", name) : "\(name) · \(task)")
        case .working:
            let dots = String(repeating: ".", count: Int(t * 2.5) % 4)
            if pet == .muse {
                let base = task.isEmpty ? L("scene.workingTask") : task
                let elapsed = since > 0 ? " · \(Self.duration(now - since))" : ""
                return Scene(pet: pet, mood: .working, t: t, title: L("state.working") + dots, subtitle: "\(name) · \(base)\(elapsed)")
            }
            if pet == .claude, !claudeTask.isEmpty {
                let elapsed = claudeSince > 0 ? " · \(Self.duration(now - claudeSince))" : ""
                return Scene(pet: pet, mood: .working, t: t, title: L("state.working") + dots, subtitle: "\(name) · \(claudeTask)\(elapsed)")
            }
            return Scene(pet: pet, mood: .working, t: t, title: L("state.working") + dots, subtitle: Lf("scene.inUse", name))
        case .done:
            return Scene(pet: pet, mood: .done, t: t, title: L("state.done"),
                         subtitle: task.isEmpty ? Lf("scene.taskDone", name) : "\(name) · \(task)")
        }
    }

    static func duration(_ s: Double) -> String {
        let s = Int(max(0, s))
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m \(s % 60)s" }
        return "\(s / 3600)h \(s % 3600 / 60)m"
    }
}

// MARK: - Vistas

final class MascotView: NSView {
    let model: StatusModel
    let compact: Bool
    var onTap: (() -> Void)?

    init(model: StatusModel, compact: Bool) {
        self.model = model
        self.compact = compact
        super.init(frame: NSRect(x: 0, y: 0, width: compact ? 46 : MascotView.fullWidth, height: 30))
        wantsLayer = true
        let tap = NSClickGestureRecognizer(target: self, action: #selector(tapped))
        tap.allowedTouchTypes = .direct
        addGestureRecognizer(tap)
        let press = NSPressGestureRecognizer(target: self, action: #selector(held))
        press.minimumPressDuration = 0.45
        press.allowedTouchTypes = .direct
        addGestureRecognizer(press)
    }
    var onHold: (() -> Void)?
    private var lastHoldAt: Double = 0
    @objc private func held(_ g: NSPressGestureRecognizer) {
        guard g.state == .began else { return }
        lastHoldAt = Date().timeIntervalSince1970
        onHold?()
    }
    required init?(coder: NSCoder) { fatalError() }

    static let fullWidth: CGFloat = 540
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: compact ? 46 : Self.fullWidth, height: 30) }

    @objc private func tapped() {
        if Date().timeIntervalSince1970 - lastHoldAt < 0.8 { return }  // fue mantener presionado, no un toque
        onTap?()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        MascotRenderer.drawScene(c, bounds: bounds, scene: model.scene(), compact: compact)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSTouchBarDelegate, NSMenuDelegate {
    let model = StatusModel()
    let trayId = NSTouchBarItem.Identifier("dev.abadx.touchbaraipets.tray")
    let mainId = NSTouchBarItem.Identifier("dev.abadx.touchbaraipets.main")
    var bar: NSTouchBar!
    var trayView: MascotView!
    var fullView: MascotView!
    var statusItem: NSStatusItem!
    var timer: Timer?
    let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    var petModeItems: [NSMenuItem] = []

    var keepShowing: Bool {
        get { UserDefaults.standard.object(forKey: "keepShowing") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "keepShowing") }
    }
    let keepItem = NSMenuItem(title: L("menu.keep"), action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ n: Notification) {
        fullView = MascotView(model: model, compact: false)
        fullView.widthAnchor.constraint(equalToConstant: MascotView.fullWidth).isActive = true
        trayView = MascotView(model: model, compact: true)
        trayView.widthAnchor.constraint(equalToConstant: 46).isActive = true
        trayView.onTap = { [weak self] in self?.showBar() }
        fullView.onTap = { [weak self] in if let self { AIDetector.activate(self.model.pet) } }
        fullView.onHold = { [weak self] in self?.model.toggleDetails() }

        bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [mainId]

        let tray = NSCustomTouchBarItem(identifier: trayId)
        tray.view = trayView
        PrivateTouchBar.addSystemTrayItem(tray)
        PrivateTouchBar.setControlStripPresence(trayId, true)
        PrivateTouchBar.showCloseBox(false)

        setupMenuBar()

        model.onChange = { [weak self] _, m in
            guard let self else { return }
            if self.keepShowing || m != .idle { self.showBar() }
            self.refreshMenuIcon()
        }
        model.tick()
        showBar()

        timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func frame() {
        model.tick()
        fullView.needsDisplay = true
        trayView.needsDisplay = true
    }

    @objc func openGitHub() {
        if let url = URL(string: "https://github.com/AbadXDev/TouchBar-AI-pets") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func showBar() { PrivateTouchBar.present(bar, trayId: trayId) }
    @objc func hideBar() { PrivateTouchBar.minimize(bar) }

    @objc private func toggleKeep(_ sender: NSMenuItem) {
        keepShowing.toggle()
        sender.state = keepShowing ? .on : .off
        if keepShowing { showBar() }
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard id == mainId else { return nil }
        let item = NSCustomTouchBarItem(identifier: id)
        item.view = fullView
        return item
    }

    // MARK: Barra de menú

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        refreshMenuIcon()
        let menu = NSMenu()
        menu.delegate = self
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let info = NSMenuItem(title: "TouchBar AI Pets v\(ver) · @AbadXDev", action: nil, keyEquivalent: "")
        info.isEnabled = false
        menu.addItem(info)
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        let show = menu.addItem(withTitle: L("menu.show"), action: #selector(showBar), keyEquivalent: "")
        show.target = self
        let hide = menu.addItem(withTitle: L("menu.hide"), action: #selector(hideBar), keyEquivalent: "")
        hide.target = self
        keepItem.action = #selector(toggleKeep(_:))
        keepItem.target = self
        keepItem.state = keepShowing ? .on : .off
        menu.addItem(keepItem)
        menu.addItem(.separator())
        // Selector de mascota
        let petMenu = NSMenu()
        let auto = petMenu.addItem(withTitle: L("menu.auto"), action: #selector(setPetMode(_:)), keyEquivalent: "")
        auto.target = self; auto.representedObject = "auto"
        petModeItems.append(auto)
        for p in Pet.allCases {
            let it = petMenu.addItem(withTitle: p.displayName, action: #selector(setPetMode(_:)), keyEquivalent: "")
            it.target = self; it.representedObject = p.rawValue
            petModeItems.append(it)
        }
        let petItem = menu.addItem(withTitle: L("menu.pet"), action: nil, keyEquivalent: "")
        menu.setSubmenu(petMenu, for: petItem)
        // Vistas previas por mascota y estado
        let previewMenu = NSMenu()
        for p in Pet.allCases {
            let sub = NSMenu()
            for (title, m) in [(L("state.idle"), Mood.idle), (L("state.working"), .working), (L("state.waiting"), .waiting), (L("state.doneAlt"), .done)] {
                let it = sub.addItem(withTitle: title, action: #selector(preview(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(p.rawValue)|\(m.rawValue)"
            }
            let head = previewMenu.addItem(withTitle: p.displayName, action: nil, keyEquivalent: "")
            previewMenu.setSubmenu(sub, for: head)
        }
        let pv = menu.addItem(withTitle: L("menu.preview"), action: nil, keyEquivalent: "")
        menu.setSubmenu(previewMenu, for: pv)
        menu.addItem(.separator())
        let gh = menu.addItem(withTitle: L("menu.github"), action: #selector(openGitHub), keyEquivalent: "")
        gh.target = self
        menu.addItem(withTitle: L("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        refreshPetModeChecks()
    }

    private func refreshPetModeChecks() {
        for it in petModeItems {
            it.state = (it.representedObject as? String) == model.petMode ? .on : .off
        }
    }

    @objc private func setPetMode(_ sender: NSMenuItem) {
        guard let mode = sender.representedObject as? String else { return }
        model.petMode = mode
        refreshPetModeChecks()
        showBar()
    }

    private func refreshMenuIcon() {
        let pet = model.pet, mood = model.mood
        let img = NSImage(size: NSSize(width: 30, height: 20), flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            MascotRenderer.drawMascot(c, rect: r.insetBy(dx: 1, dy: 1), pet: pet, mood: mood, t: 0.6)
            return true
        }
        statusItem.button?.image = img
    }

    func menuWillOpen(_ menu: NSMenu) {
        let s = model.scene()
        statusLine.title = "\(s.pet.displayName) · \(s.title.trimmingCharacters(in: CharacterSet(charactersIn: "."))) — \(s.subtitle)"
    }

    @objc private func preview(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String else { return }
        let parts = raw.split(separator: "|").map(String.init)
        guard parts.count == 2, let p = Pet(rawValue: parts[0]), let m = Mood(rawValue: parts[1]) else { return }
        showBar()
        model.startPreview(pet: p, mood: m)
    }
}

// MARK: - Modo iconos: renderiza opciones de icono (1024×1024) con las 4 mascotas y sale.
// Uso: TouchBarAIPets --render-icons <carpeta>
if let idx = CommandLine.arguments.firstIndex(of: "--render-icons"), idx + 1 < CommandLine.arguments.count {
    let dir = CommandLine.arguments[idx + 1]
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    func iconImage(_ draw: @escaping (CGContext) -> Void) -> NSImage {
        NSImage(size: NSSize(width: 1024, height: 1024), flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let path = CGPath(roundedRect: r, cornerWidth: 200, cornerHeight: 200, transform: nil)
            c.addPath(path)
            c.setFillColor(NSColor(calibratedRed: 0.11, green: 0.11, blue: 0.12, alpha: 1).cgColor)
            c.fillPath()
            draw(c)
            return true
        }
    }
    func save(_ img: NSImage, _ name: String) {
        if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
        }
    }
    let order: [Pet] = [.codex, .claude, .cursor, .muse]
    save(iconImage { c in
        for (i, p) in order.enumerated() {
            let x: CGFloat = i % 2 == 0 ? 60 : 524
            let y: CGFloat = i < 2 ? 60 : 524
            MascotRenderer.drawMascot(c, rect: NSRect(x: x, y: y, width: 440, height: 440), pet: p, mood: .idle, t: 0.6)
        }
    }, "icon-grid.png")
    save(iconImage { c in
        for (i, p) in order.enumerated() {
            MascotRenderer.drawMascot(c, rect: NSRect(x: 42 + CGFloat(i) * 240, y: 392, width: 240, height: 240), pet: p, mood: .idle, t: 0.6)
        }
    }, "icon-row.png")
    save(iconImage { c in
        MascotRenderer.drawMascot(c, rect: NSRect(x: 232, y: 90, width: 560, height: 560), pet: .muse, mood: .idle, t: 0.6)
        for (i, p) in [Pet.codex, .claude, .cursor].enumerated() {
            MascotRenderer.drawMascot(c, rect: NSRect(x: 102 + CGFloat(i) * 280, y: 700, width: 240, height: 240), pet: p, mood: .idle, t: 0.6)
        }
    }, "icon-muse.png")
    print("Iconos generados en \(dir)")
    exit(0)
}

// MARK: - Modo capturas: renderiza la Touch Bar a PNG (2170×60) y sale.
// Uso: TouchBarAIPets --render-screenshots <carpeta>
if let idx = CommandLine.arguments.firstIndex(of: "--render-screenshots"), idx + 1 < CommandLine.arguments.count {
    let dir = CommandLine.arguments[idx + 1]
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let scenes: [(Pet, Mood, String, String)] = [
        (.muse, .idle, "Listo", "Muse · Esperando"),
        (.muse, .working, "Trabajando...", "Muse · Compilando el proyecto · 23s"),
        (.muse, .waiting, "Te necesito", "Muse · Espera tu respuesta"),
        (.muse, .done, "¡Listo!", "Muse · Tarea terminada"),
        (.claude, .working, "Trabajando...", "Claude · Editando archivos · 1m 12s"),
        (.claude, .done, "¡Listo!", "Claude · Tarea terminada"),
        (.codex, .working, "Trabajando...", "Codex · En uso ahora"),
        (.cursor, .working, "Trabajando...", "Grok Build · En uso ahora"),
    ]
    for (pet, mood, title, subtitle) in scenes {
        let scene = Scene(pet: pet, mood: mood, t: 1.2, title: title, subtitle: subtitle)
        let img = NSImage(size: NSSize(width: 2170, height: 60), flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.setFillColor(NSColor.black.cgColor)
            c.fill(r)
            c.saveGState()
            c.scaleBy(x: 2, y: 2)
            MascotRenderer.drawScene(c, bounds: NSRect(x: 0, y: 0, width: 1085, height: 30), scene: scene, compact: false)
            c.restoreGState()
            return true
        }
        if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            let name = "\(pet.rawValue)-\(mood.rawValue).png"
            try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
        }
    }
    let detailScene = Scene(pet: .claude, mood: .working, t: 1.2, title: "", subtitle: "", details: [
        "Opus 5.5 · Medium",
        "Contexto: 188k/200k (94%) · Escrito: 143k tok",
        "Límites · 5 h: 42% · 7 días: 17%",
        "Sesión: touchbar-ai-pets · 2h 10m",
    ])
    let dimg = NSImage(size: NSSize(width: 2170, height: 60), flipped: true) { r in
        guard let c = NSGraphicsContext.current?.cgContext else { return false }
        c.setFillColor(NSColor.black.cgColor)
        c.fill(r)
        c.saveGState()
        c.scaleBy(x: 2, y: 2)
        MascotRenderer.drawScene(c, bounds: NSRect(x: 0, y: 0, width: 1085, height: 30), scene: detailScene, compact: false)
        c.restoreGState()
        return true
    }
    if let tiff = dimg.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
       let png = rep.representation(using: .png, properties: [:]) {
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("claude-details.png"))
    }
    let extraScenes: [(Pet, Mood, String, String, String)] = [
        (.claude, .idle, "Listo", "Claude · En espera", "claude-idle"),
        (.claude, .waiting, "Te necesito", "Claude · Te necesita", "claude-waiting"),
        (.codex, .idle, "Listo", "Codex · En espera", "codex-idle"),
        (.codex, .waiting, "Te necesito", "Codex · Te necesita", "codex-waiting"),
        (.codex, .done, "¡Listo!", "Codex · Tarea terminada", "codex-done"),
        (.cursor, .idle, "Listo", "Grok Build · En espera", "cursor-idle"),
        (.cursor, .waiting, "Te necesito", "Grok Build · Te necesita", "cursor-waiting"),
        (.cursor, .done, "¡Listo!", "Grok Build · Tarea terminada", "cursor-done"),
    ]
    for (pet, mood, title, subtitle, name) in extraScenes {
        let sc = Scene(pet: pet, mood: mood, t: 1.2, title: title, subtitle: subtitle, details: [])
        let im = NSImage(size: NSSize(width: 2170, height: 60), flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.setFillColor(NSColor.black.cgColor)
            c.fill(r)
            c.saveGState()
            c.scaleBy(x: 2, y: 2)
            MascotRenderer.drawScene(c, bounds: NSRect(x: 0, y: 0, width: 1085, height: 30), scene: sc, compact: false)
            c.restoreGState()
            return true
        }
        if let tiff = im.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
    }
    print("Capturas generadas en \(dir)")
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
