import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var dropView: DropView!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        let contentRect = NSRect(x: 0, y: 0, width: 560, height: 420)
        window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Phone Drop"
        window.center()
        window.minSize = NSSize(width: 440, height: 320)

        dropView = DropView(frame: contentRect)
        window.contentView = dropView
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

final class DropView: NSView {
    private let titleLabel = NSTextField(labelWithString: "拖曳檔案或資料夾到這裡")
    private let subtitleLabel = NSTextField(labelWithString: "會透過 USB/ADB 傳到手機的 Download/PhoneDrop 資料夾")
    private let statusLabel = NSTextField(labelWithString: "正在檢查 ADB 與手機連線…")
    private let logScrollView = NSScrollView()
    private let logTextView = NSTextView()
    private let refreshButton = NSButton(title: "重新檢查手機", target: nil, action: nil)
    private let chooseButton = NSButton(title: "選擇檔案…", target: nil, action: nil)
    private let destinationField = NSTextField(string: "/sdcard/Download/PhoneDrop")

    private var isHighlighted = false { didSet { needsDisplay = true } }
    private var isBusy = false
    private let adbPath = ADB.findADB()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
        registerForDraggedTypes([.fileURL])
        checkDevice()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        titleLabel.font = .systemFont(ofSize: 28, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.textColor = .labelColor

        subtitleLabel.font = .systemFont(ofSize: 14)
        subtitleLabel.alignment = .center
        subtitleLabel.textColor = .secondaryLabelColor

        statusLabel.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        statusLabel.alignment = .center
        statusLabel.textColor = .secondaryLabelColor

        destinationField.placeholderString = "/sdcard/Download/PhoneDrop"
        destinationField.toolTip = "手機上的目的地路徑"
        destinationField.font = .monospacedSystemFont(ofSize: 13, weight: .regular)

        refreshButton.target = self
        refreshButton.action = #selector(refreshTapped)
        chooseButton.target = self
        chooseButton.action = #selector(chooseFilesTapped)

        logTextView.isEditable = false
        logTextView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        logTextView.textColor = .systemBlue
        logTextView.insertionPointColor = .systemBlue
        logTextView.typingAttributes = [.foregroundColor: NSColor.systemBlue, .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)]
        logTextView.backgroundColor = NSColor(calibratedWhite: 0.08, alpha: 1.0)
        logScrollView.drawsBackground = true
        logScrollView.backgroundColor = NSColor(calibratedWhite: 0.08, alpha: 1.0)
        logScrollView.documentView = logTextView
        logScrollView.hasVerticalScroller = true
        logScrollView.borderType = .bezelBorder

        [titleLabel, subtitleLabel, statusLabel, destinationField, refreshButton, chooseButton, logScrollView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 42),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 10),
            subtitleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            subtitleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),

            destinationField.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 24),
            destinationField.centerXAnchor.constraint(equalTo: centerXAnchor),
            destinationField.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.72),

            statusLabel.topAnchor.constraint(equalTo: destinationField.bottomAnchor, constant: 18),
            statusLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),

            refreshButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 18),
            refreshButton.trailingAnchor.constraint(equalTo: centerXAnchor, constant: -8),
            chooseButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 18),
            chooseButton.leadingAnchor.constraint(equalTo: centerXAnchor, constant: 8),

            logScrollView.topAnchor.constraint(equalTo: refreshButton.bottomAnchor, constant: 24),
            logScrollView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            logScrollView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
            logScrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -24)
        ])

        appendLog("目的地可改；預設是手機 Download/PhoneDrop。")
        appendLog("第一次使用：手機開啟 USB 偵錯，插線後在手機上允許這台電腦。")
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let rect = bounds.insetBy(dx: 16, dy: 16)
        let path = NSBezierPath(roundedRect: rect, xRadius: 18, yRadius: 18)
        path.lineWidth = isHighlighted ? 4 : 2
        (isHighlighted ? NSColor.systemBlue : NSColor.separatorColor).setStroke()
        path.setLineDash([8, 6], count: 2, phase: 0)
        path.stroke()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !isBusy, sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) else {
            return []
        }
        isHighlighted = true
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isHighlighted = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        isHighlighted = false
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty else {
            return false
        }
        push(urls: urls)
        return true
    }

    @objc private func refreshTapped() {
        checkDevice()
    }

    @objc private func chooseFilesTapped() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "傳到手機"
        if panel.runModal() == .OK {
            push(urls: panel.urls)
        }
    }

    private func checkDevice() {
        statusLabel.stringValue = "正在檢查…"
        statusLabel.textColor = .secondaryLabelColor
        guard let adbPath else {
            statusLabel.stringValue = "找不到 adb。請安裝 Android Platform Tools。"
            statusLabel.textColor = .systemRed
            appendLog("錯誤：找不到 adb。若已安裝，請確認 /opt/homebrew/bin/adb 或 ~/Library/Android/sdk/platform-tools/adb 存在。")
            return
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let result = ADB.run(adbPath, arguments: ["devices"])
            let devices = ADB.parseAuthorizedDevices(result.output)
            DispatchQueue.main.async {
                if devices.count == 1 {
                    self.statusLabel.stringValue = "已連線：\(devices[0]) — 可以拖檔案進來"
                    self.statusLabel.textColor = .systemGreen
                } else if devices.count > 1 {
                    self.statusLabel.stringValue = "偵測到多台手機，會使用 adb 預設裝置；建議只接一台"
                    self.statusLabel.textColor = .systemOrange
                } else if result.output.contains("unauthorized") {
                    self.statusLabel.stringValue = "手機尚未授權：請看手機畫面並按允許 USB 偵錯"
                    self.statusLabel.textColor = .systemOrange
                } else {
                    self.statusLabel.stringValue = "尚未偵測到手機：請插 USB、開啟 USB 偵錯"
                    self.statusLabel.textColor = .systemRed
                }
                self.appendLog("adb devices:\n\(result.output.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
        }
    }

    private func push(urls: [URL]) {
        guard !urls.isEmpty else { return }
        guard !isBusy else {
            appendLog("目前正在傳輸，請稍候。")
            return
        }
        guard let adbPath else {
            checkDevice()
            return
        }

        let destination = normalizedDestination()
        isBusy = true
        setControls(enabled: false)
        statusLabel.stringValue = "傳輸中…"
        statusLabel.textColor = .systemBlue
        appendLog("開始傳輸 \(urls.count) 個項目到 \(destination)")

        DispatchQueue.global(qos: .userInitiated).async {
            var successCount = 0
            var failureMessages: [String] = []

            let mkdir = ADB.run(adbPath, arguments: ["shell", "mkdir", "-p", destination])
            if mkdir.exitCode != 0 {
                failureMessages.append("建立目的地失敗：\(mkdir.output)")
            } else {
                for url in urls {
                    let result = ADB.run(adbPath, arguments: ["push", url.path, destination + "/"])
                    if result.exitCode == 0 {
                        successCount += 1
                    } else {
                        failureMessages.append("\(url.lastPathComponent)：\(result.output)")
                    }
                    DispatchQueue.main.async {
                        self.appendLog("$ adb push \(url.path) \(destination)/\n\(result.output.trimmingCharacters(in: .whitespacesAndNewlines))")
                    }
                }
            }

            DispatchQueue.main.async {
                self.isBusy = false
                self.setControls(enabled: true)
                if failureMessages.isEmpty {
                    self.statusLabel.stringValue = "完成：已傳 \(successCount) 個項目到手機"
                    self.statusLabel.textColor = .systemGreen
                    NSSound(named: .init("Glass"))?.play()
                } else {
                    self.statusLabel.stringValue = "部分或全部失敗：成功 \(successCount)，失敗 \(failureMessages.count)"
                    self.statusLabel.textColor = .systemRed
                    self.appendLog("錯誤：\n" + failureMessages.joined(separator: "\n"))
                    NSSound.beep()
                }
            }
        }
    }

    private func normalizedDestination() -> String {
        var value = destinationField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { value = "/sdcard/Download/PhoneDrop" }
        while value.hasSuffix("/") && value.count > 1 { value.removeLast() }
        if !value.hasPrefix("/") { value = "/sdcard/Download/" + value }
        return value
    }

    private func setControls(enabled: Bool) {
        refreshButton.isEnabled = enabled
        chooseButton.isEnabled = enabled
        destinationField.isEnabled = enabled
    }

    private func appendLog(_ text: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let entry = "[\(timestamp)] \(text)\n\n"
        logTextView.textStorage?.append(NSAttributedString(
            string: entry,
            attributes: [
                .foregroundColor: NSColor.systemBlue,
                .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
            ]
        ))
        logTextView.scrollToEndOfDocument(nil)
    }
}

enum ADB {
    struct Result {
        let exitCode: Int32
        let output: String
    }

    static func findADB() -> String? {
        let candidates = [
            "/opt/homebrew/bin/adb",
            "/usr/local/bin/adb",
            NSHomeDirectory() + "/Library/Android/sdk/platform-tools/adb"
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static func run(_ executable: String, arguments: [String]) -> Result {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8) ?? ""
            return Result(exitCode: process.terminationStatus, output: output)
        } catch {
            return Result(exitCode: 127, output: error.localizedDescription)
        }
    }

    static func parseAuthorizedDevices(_ output: String) -> [String] {
        output.split(separator: "\n").compactMap { line in
            let parts = line.split(whereSeparator: { $0 == "\t" || $0 == " " })
            guard parts.count >= 2, parts[1] == "device", parts[0] != "List" else { return nil }
            return String(parts[0])
        }
    }
}
