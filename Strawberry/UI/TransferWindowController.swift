//
//  TransferWindowController.swift
//  Strawberry
//
//  Streams the Auto Media Sync rsync output into a plain scrolling text window.
//  Separate from the Sync Rules "Live Sync Log" (which is rule/record-bound).
//

import Cocoa

final class TransferWindowController: NSWindowController {
    static let shared = TransferWindowController()

    private var textView: NSTextView!
    private let statusLabel = NSTextField(labelWithString: "")
    private let spinner = NSProgressIndicator()
    private let disclosure = NSButton()
    private var scrollView: NSScrollView!
    private static let headerHeight: CGFloat = 44
    private static let expandedLogHeight: CGFloat = 376
    private var isExpanded = false

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: Self.headerHeight),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Auto Media Sync"
        window.center()
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false

        super.init(window: window)
        setupTextView()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupTextView() {
        guard let contentView = window?.contentView else { return }

        var scrollFrame = contentView.bounds
        scrollFrame.size.height -= Self.headerHeight

        let header = NSView(frame: NSRect(x: 0, y: scrollFrame.height, width: contentView.bounds.width, height: Self.headerHeight))
        header.autoresizingMask = [.width, .minYMargin]
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isIndeterminate = true
        disclosure.setButtonType(.pushOnPushOff)
        disclosure.bezelStyle = .disclosure
        disclosure.title = ""
        disclosure.toolTip = "Show rsync progress"
        disclosure.target = self
        disclosure.action = #selector(toggleExpanded)
        disclosure.frame = NSRect(x: 10, y: (Self.headerHeight - 20) / 2, width: 20, height: 20)
        spinner.frame = NSRect(x: 36, y: (Self.headerHeight - 16) / 2, width: 16, height: 16)
        statusLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        statusLabel.lineBreakMode = .byTruncatingMiddle
        statusLabel.frame = NSRect(x: 60, y: (Self.headerHeight - 18) / 2, width: header.bounds.width - 74, height: 18)
        statusLabel.autoresizingMask = .width
        header.addSubview(disclosure)
        header.addSubview(spinner)
        header.addSubview(statusLabel)
        contentView.addSubview(header)

        let scrollView = NSScrollView(frame: scrollFrame)
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = true
        scrollView.backgroundColor = NSColor(white: 0.1, alpha: 1)

        let contentSize = scrollView.contentSize
        let textView = NSTextView(frame: NSRect(origin: .zero, size: contentSize))
        textView.minSize = NSSize(width: 0, height: contentSize.height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = .width
        textView.textContainer?.widthTracksTextView = true
        textView.isEditable = false
        textView.isSelectable = true
        textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        textView.backgroundColor = NSColor(white: 0.1, alpha: 1)
        textView.textColor = NSColor(white: 0.9, alpha: 1)
        textView.textContainerInset = NSSize(width: 8, height: 8)

        scrollView.documentView = textView
        scrollView.isHidden = true
        contentView.addSubview(scrollView)
        self.scrollView = scrollView
        self.textView = textView
    }

    @objc private func toggleExpanded() {
        setExpanded(disclosure.state == .on)
    }

    private func setExpanded(_ expanded: Bool) {
        guard let window = window else { return }
        isExpanded = expanded
        disclosure.state = expanded ? .on : .off
        disclosure.toolTip = expanded ? "Hide rsync progress" : "Show rsync progress"
        let contentHeight = Self.headerHeight + (expanded ? Self.expandedLogHeight : 0)
        var frame = window.frame
        let newHeight = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: frame.width, height: contentHeight)).height
        frame.origin.y += frame.height - newHeight   // keep the title bar in place
        frame.size.height = newHeight
        scrollView.isHidden = !expanded
        window.styleMask = expanded ? window.styleMask.union(.resizable) : window.styleMask.subtracting(.resizable)
        window.setFrame(frame, display: true, animate: true)
        if expanded { textView.scrollRangeToVisible(NSRange(location: textView.string.count, length: 0)) }
    }

    /// Clears the log, shows "Copying & Organizing to <destination>", and brings the window to the front.
    func clearAndShow(destination: String, moving: Bool) {
        textView.string = ""
        if isExpanded { setExpanded(false) }
        statusLabel.stringValue = "\(moving ? "Moving" : "Copying") & Organizing to \(destination)"
        window?.level = .floating
        spinner.isHidden = false
        spinner.startAnimation(nil)
        showWindow(nil)
        window?.orderFrontRegardless()
    }

    /// Swaps the spinner for a finished message.
    func markFinished(destination: String, moving: Bool) {
        spinner.stopAnimation(nil)
        spinner.isHidden = true
        statusLabel.stringValue = "Finished \(moving ? "moving" : "copying") to \(destination)"
        // Stop floating over other apps once the work is done.
        window?.level = .normal
    }

    /// Appends text and scrolls to the bottom. Must be called on the main thread.
    func append(_ text: String) {
        textView.string += text
        let end = NSRange(location: textView.string.count, length: 0)
        textView.scrollRangeToVisible(end)
    }
}
