//
//  AutoMediaSyncManager.swift
//  Strawberry
//
//  When a DCIM card mounts and Auto Media Sync is configured + enabled, this
//  organizes the card in place and then rsyncs its DCIM folder to the
//  destination. A copy — the card is never emptied. Separate from Sync Rules.
//

import AppKit
import os

final class AutoMediaSyncManager {
    static let shared = AutoMediaSyncManager()

    private(set) var isSyncing = false
    /// True while the current import moves files off the card instead of copying them.
    private(set) var isMoving = false
    private(set) var transferLog = ""

    var hasTransferLog: Bool { !transferLog.isEmpty }
    var onSyncStateChanged: (() -> Void)?
    var onOutputReceived: ((String) -> Void)?

    /// Called when a volume mounts. If Auto Media Sync is configured + enabled and
    /// the volume has a DCIM folder, organizes it then rsyncs to the destination (or moves, if chosen).
    func checkAndSyncForMountedVolume(_ volumeURL: URL) {
        guard let config = AutoMediaSyncStore.shared.config, config.isEnabled else { return }
        guard MediaOrganizer.canRunOnVolume(volume: volumeURL) else { return }

        var moving = config.moveFiles
        if config.confirmBeforeCopy {
            guard let choice = confirmTransfer(volume: volumeURL, destination: config.destinationURL) else { return }
            moving = choice
        }

        let sourceURL = volumeURL.appendingPathComponent("DCIM", isDirectory: true)

        DispatchQueue.main.async {
            self.transferLog = ""
            self.isMoving = moving
            self.isSyncing = true
            self.notifyStateChanged()
        }

        DispatchQueue.global(qos: .utility).async {
            MediaOrganizer.runOnVolume(volume: volumeURL)
            self.runRsync(source: sourceURL, destination: config.destinationURL, move: moving)
            DispatchQueue.main.async {
                self.isSyncing = false
                self.notifyStateChanged()
            }
        }
    }

    /// "Copy or move?" prompt. Returns nil to skip this card, false to copy, true to move.
    /// Ticking "Don't ask again" stops the prompt for good and remembers the chosen
    /// mode (change it or re-enable the prompt from the Auto Media Sync menu).
    private func confirmTransfer(volume: URL, destination: URL) -> Bool? {
        PanelHelper.activateApp()
        let alert = NSAlert()
        alert.messageText = "Copy & Organize “\(volume.lastPathComponent)”?"
        alert.informativeText = "Organize the photos into Year / Month-Day folders and transfer them to \(destination.path).\n\nCopy leaves the card untouched. Move deletes each file from the card once it is safely at the destination."
        alert.addButton(withTitle: "Copy & Organize")
        alert.addButton(withTitle: "Move & Organize")
        alert.addButton(withTitle: "Skip")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        let response = alert.runModal()
        let choice: Bool?
        switch response {
        case .alertFirstButtonReturn:  choice = false
        case .alertSecondButtonReturn: choice = true
        default:                       choice = nil
        }
        if alert.suppressionButton?.state == .on {
            AutoMediaSyncStore.shared.setConfirmBeforeCopy(false)
            if let move = choice { AutoMediaSyncStore.shared.setMoveFiles(move) }
            NotificationCenter.default.post(name: .dsConfigChanged, object: nil)
        }
        return choice
    }

    private func notifyStateChanged() {
        onSyncStateChanged?()
        NotificationCenter.default.post(name: .dsRunStateChanged, object: nil)
    }

    private func runRsync(source: URL, destination: URL, move: Bool) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: Store.shared.config.rsyncPath)
        // -a: archive (recursive + preserve metadata)
        // -u: update (skip files that are newer on the receiver)
        // -v: verbose (log each transferred file)
        // --remove-source-files (move only): delete a file from the card only after rsync
        // has transferred it successfully; files it skipped stay on the card.
        process.arguments = ["-auv"] + (move ? ["--remove-source-files"] : []) + ["--", source.path + "/", destination.path + "/"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                self?.transferLog += text
                self?.onOutputReceived?(text)
            }
        }

        do {
            try process.run()
            process.waitUntilExit()
            pipe.fileHandleForReading.readabilityHandler = nil
            log.info("Auto Media Sync rsync finished: \(source.path) → \(destination.path), exit code \(process.terminationStatus)")
        } catch {
            log.error("Auto Media Sync rsync failed to start: \(error.localizedDescription)")
        }
    }
}
