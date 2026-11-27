import AppKit
import QuickLookThumbnailing
import ServiceManagement

// MARK: - Ayarlar

enum Config {
    /// Sağ kenardaki tetikleme bölgesinin ekran altına olan uzaklıkları (pt)
    static let zoneBottomOffset: CGFloat = 70
    static let zoneTopOffset: CGFloat = 250
    /// Kenara ne kadar yakın olunca tetiklensin (pt)
    static let edgeTolerance: CGFloat = 2
    /// İmleç bölgede bu kadar bekleyince panel açılır (sn)
    static let dwell: TimeInterval = 0.15
    /// İmleç panelden çıkınca bu kadar sonra kapanır (sn)
    static let hideDelay: TimeInterval = 0.5
    static let panelSize = NSSize(width: 340, height: 180)
    static let maxItems = 40
    static let extensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "gif", "pdf", "mov", "mp4"]

    static var screenshotFolder: URL {
        if let loc = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), !loc.isEmpty {
            let expanded = (loc as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir), isDir.boolValue {
                return URL(fileURLWithPath: expanded, isDirectory: true)
            }
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
    }
}

extension NSImage {
    /// NSVisualEffectView.maskImage için esneyebilen yuvarlak köşeli maske
    static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

// MARK: - Görünüm

/// Açık ve koyu mod arasında elle geçiş. Sistem görünümünü izleyen üçüncü bir durum yoktur.
enum AppearanceMode: String {
    case light
    case dark

    private static let key = "appearanceMode"

    static var current: AppearanceMode {
        get { AppearanceMode(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .light }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
            newValue.apply()
        }
    }

    /// Uygulama görünümünü ayarlamak, panellerin saydam arka plan malzemesini de yeniden boyar.
    func apply() {
        NSApp.appearance = NSAppearance(named: self == .dark ? .darkAqua : .aqua)
    }

    var symbolName: String { self == .light ? "sun.max.fill" : "moon.fill" }
    var label: String { self == .light ? "Açık mod" : "Koyu mod" }
    var next: AppearanceMode { self == .light ? .dark : .light }
}

// MARK: - Dosya satırı (sürüklenebilir)

final class ShotRowView: NSView, NSDraggingSource {
    let url: URL
    private let imageView = NSImageView()
    private var mouseDownPoint: NSPoint?
    var onDragStateChange: ((Bool) -> Void)?
    private var hovering = false { didSet { needsDisplay = true } }

    init(url: URL, date: Date?) {
        self.url = url
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 8

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 4
        imageView.layer?.masksToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = NSWorkspace.shared.icon(forFile: url.path)

        let name = NSTextField(labelWithString: url.deletingPathExtension().lastPathComponent)
        name.font = .systemFont(ofSize: 13)
        name.lineBreakMode = .byTruncatingMiddle
        name.translatesAutoresizingMaskIntoConstraints = false

        let sub = NSTextField(labelWithString: date.map { Self.relative.localizedString(for: $0, relativeTo: Date()) } ?? "")
        sub.font = .systemFont(ofSize: 10)
        sub.textColor = .secondaryLabelColor
        sub.translatesAutoresizingMaskIntoConstraints = false

        addSubview(imageView); addSubview(name); addSubview(sub)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 64),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 80),
            imageView.heightAnchor.constraint(equalToConstant: 52),
            name.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
            name.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            name.bottomAnchor.constraint(equalTo: centerYAnchor, constant: -1),
            sub.leadingAnchor.constraint(equalTo: name.leadingAnchor),
            sub.trailingAnchor.constraint(equalTo: name.trailingAnchor),
            sub.topAnchor.constraint(equalTo: centerYAnchor, constant: 2),
        ])

        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        loadThumbnail()
        toolTip = "Sürükle-bırak • Çift tık: aç • Sağ tık: seçenekler"
    }

    required init?(coder: NSCoder) { fatalError() }

    static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.unitsStyle = .full
        return f
    }()

    private func loadThumbnail() {
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let req = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 160, height: 104), scale: scale, representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: req) { [weak self] rep, _ in
            guard let rep else { return }
            DispatchQueue.main.async { self?.imageView.image = rep.nsImage }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        if hovering {
            NSColor.labelColor.withAlphaComponent(0.06).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
        }
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        mouseDownPoint = event.locationInWindow
        if event.clickCount == 2 { NSWorkspace.shared.open(url) }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDownPoint else { return }
        let p = event.locationInWindow
        guard hypot(p.x - start.x, p.y - start.y) > 3 else { return }
        mouseDownPoint = nil

        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        let dragImage = imageView.image ?? NSWorkspace.shared.icon(forFile: url.path)
        let frame = convert(imageView.frame, from: self)
        item.setDraggingFrame(frame, contents: dragImage)
        onDragStateChange?(true)
        beginDraggingSession(with: [item], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .link, .generic, .move] : .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        onDragStateChange?(false)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let m = NSMenu()
        m.addItem(withTitle: "Aç", action: #selector(openFile), keyEquivalent: "").target = self
        m.addItem(withTitle: "Finder'da Göster", action: #selector(reveal), keyEquivalent: "").target = self
        m.addItem(withTitle: "Kopyala", action: #selector(copyFile), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Çöp Sepetine Taşı", action: #selector(trash), keyEquivalent: "").target = self
        return m
    }

    @objc private func openFile() { NSWorkspace.shared.open(url) }
    @objc private func reveal() { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    @objc private func copyFile() {
        let pb = NSPasteboard.general
        pb.clearContents()
        var objs: [NSPasteboardWriting] = [url as NSURL]
        if let img = NSImage(contentsOf: url) { objs.append(img) }
        pb.writeObjects(objs)
    }
    @objc private func trash() {
        NSWorkspace.shared.recycle([url]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.removeFromSuperview() }
        }
    }
}

// MARK: - Panel

final class FlippedView: NSView { override var isFlipped: Bool { true } }

final class ShotsPanel: NSPanel {
    private let stack = NSStackView()
    private let emptyLabel = NSTextField(labelWithString: "Henüz ekran görüntüsü yok")
    var isDragging = false

    init() {
        super.init(contentRect: NSRect(origin: .zero, size: Config.panelSize),
                   styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: false)
        level = .popUpMenu
        isFloatingPanel = true
        hidesOnDeactivate = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.state = .active
        effect.blendingMode = .behindWindow
        // Köşeleri katman yarıçapı yerine maskeyle yuvarlatmak, pencere şeklini ve gölgesini de
        // kapsar. Aksi halde açık arka planların önünde köşelerde dikdörtgen kenar kalıntısı görünür.
        effect.maskImage = .roundedMask(radius: 14)
        contentView = effect

        let title = NSTextField(labelWithString: "Ekran Görüntüleri")
        title.font = .boldSystemFont(ofSize: 13)
        title.translatesAutoresizingMaskIntoConstraints = false

        let folderBtn = Self.headerButton(symbol: "folder", tip: "Klasörü Finder'da aç", target: self, action: #selector(openFolder))


        let divider = NSBox()
        divider.boxType = .separator
        divider.translatesAutoresizingMaskIntoConstraints = false

        stack.orientation = .vertical
        stack.spacing = 2
        stack.alignment = .leading
        stack.translatesAutoresizingMaskIntoConstraints = false

        let doc = FlippedView()
        doc.translatesAutoresizingMaskIntoConstraints = false
        doc.addSubview(stack)

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = doc
        scroll.translatesAutoresizingMaskIntoConstraints = false

        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        [title, folderBtn, divider, scroll, emptyLabel].forEach(effect.addSubview)
        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: effect.topAnchor, constant: 10),
            title.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 12),
            folderBtn.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            folderBtn.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -12),
            divider.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 10),
            divider.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 4),
            scroll.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -6),
            scroll.bottomAnchor.constraint(equalTo: effect.bottomAnchor, constant: -6),
            doc.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            doc.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            doc.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            stack.topAnchor.constraint(equalTo: doc.topAnchor),
            stack.leadingAnchor.constraint(equalTo: doc.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: doc.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: doc.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: effect.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: effect.centerYAnchor),
        ])
    }

    override var canBecomeKey: Bool { false }

    @objc private func openFolder() { NSWorkspace.shared.open(Config.screenshotFolder) }

    static func headerButton(symbol: String, tip: String, target: AnyObject, action: Selector) -> NSButton {
        let b = NSButton(image: NSImage(systemSymbolName: symbol, accessibilityDescription: tip)!, target: target, action: action)
        b.isBordered = false
        b.contentTintColor = .secondaryLabelColor
        b.toolTip = tip
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }

    func reload() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let keys: [URLResourceKey] = [.creationDateKey, .isRegularFileKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: Config.screenshotFolder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        let items = files
            .filter { Config.extensions.contains($0.pathExtension.lowercased()) }
            .map { ($0, (try? $0.resourceValues(forKeys: Set(keys)).creationDate) ?? .distantPast) }
            .sorted { $0.1 > $1.1 }
            .prefix(Config.maxItems)

        emptyLabel.isHidden = !items.isEmpty
        for (url, date) in items {
            let row = ShotRowView(url: url, date: date)
            row.onDragStateChange = { [weak self] dragging in self?.isDragging = dragging }
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
    }
}

// MARK: - Menü çubuğu paneli
//
// NSMenu her zaman sistem görünümünü kullanır ve uygulamanın açık/koyu mod seçimini
// yansıtmaz. Menü içeriği bu nedenle ayrı bir panel olarak çizilir.

final class MenuRowView: NSView {
    private let label: NSTextField
    private let check = NSImageView()
    private let onClick: () -> Void
    private var hovering = false { didSet { needsDisplay = true } }

    var isChecked: Bool? {
        didSet {
            check.isHidden = isChecked != true
        }
    }

    init(title: String, checked: Bool? = nil, onClick: @escaping () -> Void) {
        label = NSTextField(labelWithString: title)
        self.onClick = onClick
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        label.font = .systemFont(ofSize: 13)
        label.translatesAutoresizingMaskIntoConstraints = false
        check.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: "Açık")
        check.contentTintColor = .secondaryLabelColor
        check.translatesAutoresizingMaskIntoConstraints = false

        addSubview(label); addSubview(check)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 26),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            check.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            check.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        defer { isChecked = checked }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        if hovering {
            NSColor.labelColor.withAlphaComponent(0.06).setFill()
            NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
        }
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onClick() }
    }
}

final class MenuPanel: NSPanel {
    private let stack = NSStackView()
    private let appearanceBtn = NSButton()
    static let width: CGFloat = 250

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 100),
                   styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        level = .popUpMenu
        hidesOnDeactivate = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]

        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.state = .active
        effect.blendingMode = .behindWindow
        // Köşeleri katman yarıçapı yerine maskeyle yuvarlatmak, pencere şeklini ve gölgesini de
        // kapsar. Aksi halde açık arka planların önünde köşelerde dikdörtgen kenar kalıntısı görünür.
        effect.maskImage = .roundedMask(radius: 10)
        contentView = effect

        let title = NSTextField(labelWithString: "Ekran Görüntüleri")
        title.font = .boldSystemFont(ofSize: 13)
        title.translatesAutoresizingMaskIntoConstraints = false

        appearanceBtn.target = self
        appearanceBtn.action = #selector(toggleAppearance)
        appearanceBtn.isBordered = false
        appearanceBtn.contentTintColor = .secondaryLabelColor
        appearanceBtn.translatesAutoresizingMaskIntoConstraints = false
        updateAppearanceButton()

        let divider = NSBox()
        divider.boxType = .separator
        divider.translatesAutoresizingMaskIntoConstraints = false

        stack.orientation = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false

        [title, appearanceBtn, divider, stack].forEach(effect.addSubview)
        NSLayoutConstraint.activate([
            effect.widthAnchor.constraint(equalToConstant: Self.width),
            title.topAnchor.constraint(equalTo: effect.topAnchor, constant: 10),
            title.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 12),
            appearanceBtn.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            appearanceBtn.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -12),
            divider.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 10),
            divider.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            stack.topAnchor.constraint(equalTo: divider.bottomAnchor, constant: 5),
            stack.leadingAnchor.constraint(equalTo: effect.leadingAnchor, constant: 5),
            stack.trailingAnchor.constraint(equalTo: effect.trailingAnchor, constant: -5),
            stack.bottomAnchor.constraint(equalTo: effect.bottomAnchor, constant: -5),
        ])
    }

    override var canBecomeKey: Bool { false }

    func setRows(_ groups: [[MenuRowView]]) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, group) in groups.enumerated() {
            if i > 0 {
                let sep = NSBox()
                sep.boxType = .separator
                stack.addArrangedSubview(sep)
                sep.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
            }
            for row in group {
                stack.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            }
        }
    }

    private func updateAppearanceButton() {
        let mode = AppearanceMode.current
        appearanceBtn.image = NSImage(systemSymbolName: mode.symbolName, accessibilityDescription: mode.label)
        appearanceBtn.toolTip = mode.label
    }

    @objc private func toggleAppearance() {
        AppearanceMode.current = AppearanceMode.current.next
        updateAppearanceButton()
    }

    func show(below button: NSStatusBarButton) {
        guard let buttonWindow = button.window, let screen = buttonWindow.screen ?? NSScreen.main else { return }
        contentView?.layoutSubtreeIfNeeded()
        let size = contentView?.fittingSize ?? frame.size
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let x = min(max(anchor.minX, screen.visibleFrame.minX + 8), screen.visibleFrame.maxX - size.width - 8)
        setFrame(NSRect(x: x, y: anchor.minY - size.height - 4, width: size.width, height: size.height), display: true)
        orderFrontRegardless()
    }
}

// MARK: - Uygulama

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let panel = ShotsPanel()
    private let menuPanel = MenuPanel()
    private var timer: Timer?
    private var zoneEnteredAt: Date?
    private var hideAt: Date?
    /// Menüden açılan panelin, imleç ilk kez üzerine gelene dek açık kalacağını belirtir
    private var awaitingEntry = false
    private var enabled = true

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppearanceMode.current.apply()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "photo.on.rectangle.angled", accessibilityDescription: "ShotBar")
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggleMenu)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])

        // Uygulama dışına yapılan tıklama, menü panelini ve henüz üzerine gelinmemiş görüntü panelini kapatır
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self else { return }
            self.closeMenu()
            if self.awaitingEntry, self.panel.isVisible {
                self.awaitingEntry = false
                self.panel.orderOut(nil)
            }
        }

        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    @objc private func toggleMenu() {
        if menuPanel.isVisible { closeMenu(); return }
        guard let button = statusItem.button else { return }
        let loginOn = SMAppService.mainApp.status == .enabled
        menuPanel.setRows([
            [MenuRowView(title: "Paneli Göster") { [weak self] in self?.closeMenu(); self?.showFromMenu() },
             MenuRowView(title: "Klasörü Aç") { [weak self] in self?.closeMenu(); self?.openFolder() }],
            [MenuRowView(title: "Köşe Tetikleyici Açık", checked: enabled) { [weak self] in self?.enabled.toggle(); self?.refreshMenu() },
             MenuRowView(title: "Oturum Açılışında Başlat", checked: loginOn) { [weak self] in self?.toggleLogin(); self?.refreshMenu() }],
            [MenuRowView(title: "Çıkış") { NSApp.terminate(nil) }],
        ])
        menuPanel.show(below: button)
        button.highlight(true)
    }

    private func refreshMenu() {
        closeMenu()
        toggleMenu()
    }

    private func closeMenu() {
        guard menuPanel.isVisible else { return }
        menuPanel.orderOut(nil)
        statusItem.button?.highlight(false)
    }

    private func showFromMenu() {
        guard let screen = NSScreen.main else { return }
        show(on: screen)
        // Menüden açılışta imleç panelin dışındadır. Kapanma sayacı, imleç panele ilk kez
        // girene dek başlamaz; sonrasında köşeden açılan panelle aynı kurallar geçerlidir.
        awaitingEntry = true
    }
    private func openFolder() { NSWorkspace.shared.open(Config.screenshotFolder) }
    private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSLog("Login item hatası: \(error)")
        }
    }

    private func triggerZone(for screen: NSScreen) -> NSRect {
        let f = screen.frame
        return NSRect(x: f.maxX - Config.edgeTolerance,
                      y: f.minY + Config.zoneBottomOffset,
                      width: Config.edgeTolerance + 1,
                      height: Config.zoneTopOffset - Config.zoneBottomOffset)
    }

    private func tick() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        let inZone = enabled && screen.map { NSMouseInRect(mouse, triggerZone(for: $0), false) } == true

        if panel.isVisible {
            let inPanel = NSMouseInRect(mouse, panel.frame.insetBy(dx: -24, dy: -24), false)
            if inPanel { awaitingEntry = false }
            let keep = awaitingEntry || panel.isDragging || inZone || inPanel
            if keep {
                hideAt = nil
            } else if let h = hideAt {
                if Date() >= h { panel.orderOut(nil); hideAt = nil }
            } else {
                hideAt = Date().addingTimeInterval(Config.hideDelay)
            }
            return
        }

        if inZone, let screen {
            if let t = zoneEnteredAt {
                if Date().timeIntervalSince(t) >= Config.dwell { show(on: screen); zoneEnteredAt = nil }
            } else {
                zoneEnteredAt = Date()
            }
        } else {
            zoneEnteredAt = nil
        }
    }

    private func show(on screen: NSScreen) {
        panel.reload()
        let vf = screen.visibleFrame
        let size = Config.panelSize
        let origin = NSPoint(x: vf.maxX - size.width - 8,
                             y: max(vf.minY + 8, screen.frame.minY + Config.zoneBottomOffset - 10))
        awaitingEntry = false
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 1
        }
        hideAt = nil
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
