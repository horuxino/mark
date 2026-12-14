import AppKit

enum MarkColors {
    static let canvas = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 22/255, green: 22/255, blue: 24/255, alpha: 1)
            : NSColor(red: 252/255, green: 251/255, blue: 249/255, alpha: 1)
    }

    static let border = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.08)
            : NSColor(red: 28/255, green: 27/255, blue: 25/255, alpha: 0.08)
    }

    static let activePill = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.095)
            : NSColor(red: 28/255, green: 27/255, blue: 25/255, alpha: 0.068)
    }

    static let hoverPill = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.05)
            : NSColor(red: 28/255, green: 27/255, blue: 25/255, alpha: 0.038)
    }

    static let primaryText = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 235/255, green: 234/255, blue: 230/255, alpha: 1)
            : NSColor(red: 28/255, green: 27/255, blue: 25/255, alpha: 1)
    }

    static let secondaryText = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 150/255, green: 148/255, blue: 142/255, alpha: 1)
            : NSColor(red: 112/255, green: 108/255, blue: 100/255, alpha: 1)
    }

    static let accent = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 88/255, green: 166/255, blue: 255/255, alpha: 1)
            : NSColor(red: 0/255, green: 102/255, blue: 204/255, alpha: 1)
    }
}

struct TabBarActions {
    let selectTab: (String) -> Void
    let closeTab: (String) -> Void
    let closeOtherTabs: (String) -> Void
    let newTab: () -> Void
    let toggleRaw: () -> Void
    let toggleFont: () -> Void
    let revealInFinder: (TabDocument) -> Void
    let copyPath: (TabDocument) -> Void
}

@MainActor
final class TabBarView: NSView {
    private let actions: TabBarActions

    private let bottomHairline = NSView()
    private let singleTitleStack = NSStackView()
    private let singleDirtyDot = NSView()
    private let singleTitleLabel = NSTextField(labelWithString: "")

    private let tabsContainer = NSView()
    private let tabsStack = NSStackView()

    private let trailingStack = NSStackView()
    private let rawButton: ChromeIconButton
    private let fontButton: ChromeIconButton
    private let newTabButton: ChromeIconButton

    private weak var currentSingleTab: TabDocument?

    init(actions: TabBarActions) {
        self.actions = actions
        self.rawButton = ChromeIconButton(
            symbolName: "chevron.left.forwardslash.chevron.right",
            tooltip: "Alternar Markdown crudo (⌘/)",
            onClick: actions.toggleRaw
        )
        self.fontButton = ChromeIconButton(
            symbolName: "textformat",
            tooltip: "Cambiar tipografía Sans / Serif",
            onClick: actions.toggleFont
        )
        self.newTabButton = ChromeIconButton(
            symbolName: "plus",
            tooltip: "Nueva pestaña (⌘T)",
            onClick: actions.newTab
        )
        super.init(frame: .zero)
        wantsLayer = true
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    override var mouseDownCanMoveWindow: Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.performZoom(nil)
        } else {
            window?.performDrag(with: event)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyDynamicColors()
    }

    private func applyDynamicColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = MarkColors.canvas.cgColor
            bottomHairline.layer?.backgroundColor = MarkColors.border.cgColor
            singleDirtyDot.layer?.backgroundColor = MarkColors.accent.cgColor
            singleTitleLabel.textColor = MarkColors.secondaryText
        }
        rawButton.refreshAppearance()
        fontButton.refreshAppearance()
        newTabButton.refreshAppearance()
        for view in tabsStack.arrangedSubviews {
            (view as? TabPillView)?.refreshAppearance()
        }
    }

    private func setupUI() {
        // Bottom hairline
        bottomHairline.wantsLayer = true
        bottomHairline.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bottomHairline)

        // Single-document centered title
        singleDirtyDot.wantsLayer = true
        singleDirtyDot.layer?.cornerRadius = 3
        singleDirtyDot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            singleDirtyDot.widthAnchor.constraint(equalToConstant: 6),
            singleDirtyDot.heightAnchor.constraint(equalToConstant: 6)
        ])

        singleTitleLabel.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        singleTitleLabel.lineBreakMode = .byTruncatingMiddle
        singleTitleLabel.maximumNumberOfLines = 1
        singleTitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        singleTitleStack.orientation = .horizontal
        singleTitleStack.alignment = .centerY
        singleTitleStack.spacing = 6
        singleTitleStack.translatesAutoresizingMaskIntoConstraints = false
        singleTitleStack.addArrangedSubview(singleDirtyDot)
        singleTitleStack.addArrangedSubview(singleTitleLabel)
        addSubview(singleTitleStack)

        // Multi-tab strip (Safari-style horizontal bar inside unified titlebar)
        tabsContainer.translatesAutoresizingMaskIntoConstraints = false
        tabsStack.orientation = .horizontal
        tabsStack.alignment = .centerY
        tabsStack.distribution = .fill
        tabsStack.spacing = 4
        tabsStack.translatesAutoresizingMaskIntoConstraints = false
        tabsContainer.addSubview(tabsStack)
        addSubview(tabsContainer)

        NSLayoutConstraint.activate([
            tabsStack.leadingAnchor.constraint(equalTo: tabsContainer.leadingAnchor),
            tabsStack.trailingAnchor.constraint(lessThanOrEqualTo: tabsContainer.trailingAnchor),
            tabsStack.centerYAnchor.constraint(equalTo: tabsContainer.centerYAnchor)
        ])

        // Trailing controls
        trailingStack.orientation = .horizontal
        trailingStack.alignment = .centerY
        trailingStack.spacing = 3
        trailingStack.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.addArrangedSubview(rawButton)
        trailingStack.addArrangedSubview(fontButton)
        trailingStack.addArrangedSubview(newTabButton)
        addSubview(trailingStack)

        NSLayoutConstraint.activate([
            bottomHairline.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomHairline.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomHairline.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomHairline.heightAnchor.constraint(equalToConstant: 0.5),

            trailingStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            trailingStack.centerYAnchor.constraint(equalTo: centerYAnchor),

            singleTitleStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            singleTitleStack.centerYAnchor.constraint(equalTo: centerYAnchor),
            singleTitleStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 86),
            singleTitleStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingStack.leadingAnchor, constant: -12),

            tabsContainer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 78),
            tabsContainer.trailingAnchor.constraint(equalTo: trailingStack.leadingAnchor, constant: -10),
            tabsContainer.topAnchor.constraint(equalTo: topAnchor),
            tabsContainer.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        applyDynamicColors()
    }

    func update(store: TabStore) {
        let isSingle = store.tabs.count <= 1
        singleTitleStack.isHidden = !isSingle
        tabsContainer.isHidden = isSingle

        rawButton.isActive = store.activeTab?.isRawMode ?? false
        fontButton.isActive = store.fontFamily == "serif"
        fontButton.toolTip = store.fontFamily == "serif" ? "Cambiar a tipografía Sans" : "Cambiar a tipografía Serif"

        if isSingle {
            let tab = store.activeTab
            currentSingleTab = tab
            singleTitleLabel.stringValue = tab?.title ?? ""
            singleDirtyDot.isHidden = !(tab?.isDirty ?? false)
            singleTitleStack.toolTip = tab?.fileURL?.path ?? "Documento sin guardar"
        } else {
            currentSingleTab = nil
            for old in tabsStack.arrangedSubviews {
                tabsStack.removeArrangedSubview(old)
                old.removeFromSuperview()
            }
            for tab in store.tabs {
                let pill = TabPillView(
                    tab: tab,
                    isActive: tab.id == store.activeTabId,
                    actions: actions
                )
                tabsStack.addArrangedSubview(pill)
            }
        }

        applyDynamicColors()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard let tab = currentSingleTab, tab.fileURL != nil else { return nil }
        let menu = NSMenu()
        let reveal = menu.addItem(withTitle: "Mostrar en Finder", action: #selector(contextRevealSingle), keyEquivalent: "")
        reveal.target = self
        let copy = menu.addItem(withTitle: "Copiar ruta", action: #selector(contextCopySingle), keyEquivalent: "")
        copy.target = self
        return menu
    }

    @objc private func contextRevealSingle() {
        if let tab = currentSingleTab { actions.revealInFinder(tab) }
    }

    @objc private func contextCopySingle() {
        if let tab = currentSingleTab { actions.copyPath(tab) }
    }
}

@MainActor
private final class TabPillView: NSView {
    private let tab: TabDocument
    private let isActive: Bool
    private let actions: TabBarActions

    private var isHovering = false
    private let dotView = NSView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let closeButton = NSButton()
    private var tracking: NSTrackingArea?

    init(tab: TabDocument, isActive: Bool, actions: TabBarActions) {
        self.tab = tab
        self.isActive = isActive
        self.actions = actions
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 7
        translatesAutoresizingMaskIntoConstraints = false
        toolTip = tab.fileURL?.path ?? "Documento sin guardar"
        setup()
        refreshAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    private func setup() {
        dotView.wantsLayer = true
        dotView.layer?.cornerRadius = 3
        dotView.translatesAutoresizingMaskIntoConstraints = false
        dotView.isHidden = !tab.isDirty

        titleLabel.stringValue = tab.title
        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: isActive ? .medium : .regular)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        titleLabel.maximumNumberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        closeButton.isBordered = false
        closeButton.title = ""
        closeButton.image = NSImage(
            systemSymbolName: "xmark",
            accessibilityDescription: "Cerrar pestaña"
        )?.withSymbolConfiguration(.init(pointSize: 8.5, weight: .semibold))
        closeButton.target = self
        closeButton.action = #selector(handleClose)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.alphaValue = isActive ? 0.72 : 0.0

        let stack = NSStackView(views: [dotView, titleLabel, closeButton])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 27),
            widthAnchor.constraint(lessThanOrEqualToConstant: 205),
            dotView.widthAnchor.constraint(equalToConstant: 6),
            dotView.heightAnchor.constraint(equalToConstant: 6),
            closeButton.widthAnchor.constraint(equalToConstant: 15),
            closeButton.heightAnchor.constraint(equalToConstant: 15),

            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        refreshAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        refreshAppearance()
    }

    override func mouseDown(with event: NSEvent) {
        actions.selectTab(tab.id)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        let close = menu.addItem(withTitle: "Cerrar pestaña", action: #selector(handleClose), keyEquivalent: "")
        close.target = self
        let closeOthers = menu.addItem(withTitle: "Cerrar las demás pestañas", action: #selector(handleCloseOthers), keyEquivalent: "")
        closeOthers.target = self
        if tab.fileURL != nil {
            menu.addItem(.separator())
            let reveal = menu.addItem(withTitle: "Mostrar en Finder", action: #selector(handleReveal), keyEquivalent: "")
            reveal.target = self
            let copy = menu.addItem(withTitle: "Copiar ruta", action: #selector(handleCopyPath), keyEquivalent: "")
            copy.target = self
        }
        return menu
    }

    func refreshAppearance() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            if isActive {
                layer?.backgroundColor = MarkColors.activePill.cgColor
                titleLabel.textColor = MarkColors.primaryText
            } else if isHovering {
                layer?.backgroundColor = MarkColors.hoverPill.cgColor
                titleLabel.textColor = MarkColors.primaryText
            } else {
                layer?.backgroundColor = NSColor.clear.cgColor
                titleLabel.textColor = MarkColors.secondaryText
            }
            dotView.layer?.backgroundColor = MarkColors.accent.cgColor
            closeButton.contentTintColor = MarkColors.secondaryText
            closeButton.alphaValue = (isHovering || isActive) ? 0.85 : 0.0
        }
    }

    @objc private func handleClose() { actions.closeTab(tab.id) }
    @objc private func handleCloseOthers() { actions.closeOtherTabs(tab.id) }
    @objc private func handleReveal() { actions.revealInFinder(tab) }
    @objc private func handleCopyPath() { actions.copyPath(tab) }
}

@MainActor
private final class ChromeIconButton: NSButton {
    private let onClick: () -> Void
    private var isHovering = false
    private var tracking: NSTrackingArea?

    var isActive: Bool = false {
        didSet { refreshAppearance() }
    }

    init(symbolName: String, tooltip: String, onClick: @escaping () -> Void) {
        self.onClick = onClick
        super.init(frame: .zero)
        isBordered = false
        title = ""
        toolTip = tooltip
        wantsLayer = true
        layer?.cornerRadius = 6
        translatesAutoresizingMaskIntoConstraints = false
        image = NSImage(systemSymbolName: symbolName, accessibilityDescription: tooltip)?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
        target = self
        action = #selector(pressed)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 26),
            heightAnchor.constraint(equalToConstant: 24)
        ])
        refreshAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) not supported")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        refreshAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        refreshAppearance()
    }

    func refreshAppearance() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            if isActive {
                layer?.backgroundColor = MarkColors.activePill.cgColor
                contentTintColor = MarkColors.accent
            } else if isHovering {
                layer?.backgroundColor = MarkColors.hoverPill.cgColor
                contentTintColor = MarkColors.primaryText
            } else {
                layer?.backgroundColor = NSColor.clear.cgColor
                contentTintColor = MarkColors.secondaryText
            }
        }
    }

    @objc private func pressed() {
        onClick()
    }
}
