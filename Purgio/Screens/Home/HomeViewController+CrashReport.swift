//
//  HomeViewController+CrashReport.swift
//  Purgio
//
//  Created by ZeynepMüslim on 9.12.2026.
//

import MessageUI
import UIKit

// MARK: - Strings
private enum Strings {
    static let title = NSLocalizedString("crashReport.title", comment: "Alert title after the app crashed")
    static let message = NSLocalizedString("crashReport.message", comment: "Alert message offering to send the crash report")
    static let send = NSLocalizedString("crashReport.send", comment: "Send the crash report")
    static let dontSend = NSLocalizedString("crashReport.dontSend", comment: "Discard the crash report")
}

/// After a crash, Home offers once to send the report `CrashReporter` saved. Mail sends it, not Purgio, so the app's
/// internet setting doesn't apply; without a Mail account the share sheet takes the files instead.
extension HomeViewController: MFMailComposeViewControllerDelegate {

    private static let reportRecipient = "zeynep.muslim@icloud.com"

    /// Shows the offer when a report waits and Home is on screen with nothing over it (onboarding and the permission
    /// sheet come first; a report that arrives while another screen shows waits for the next launch).
    func presentCrashReportPromptIfNeeded() {
        guard view.window != nil, presentedViewController == nil,
              navigationController?.topViewController === self,
              CrashReporter.shared.hasPendingReport else { return }

        let alert = UIAlertController(title: Strings.title, message: Strings.message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: Strings.dontSend, style: .cancel) { _ in
            AppLog.breadcrumb(.app, "crash report declined")
            CrashReporter.shared.discardPendingReport()
        })
        alert.addAction(UIAlertAction(title: Strings.send, style: .default) { [weak self] _ in
            self?.sendCrashReport()
        })
        alert.preferredAction = alert.actions.last
        present(alert, animated: true)
    }

    private func sendCrashReport() {
        guard let report = CrashReporter.shared.pendingReport() else { return }

        guard MFMailComposeViewController.canSendMail() else {
            shareCrashReport(report)
            return
        }

        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = self
        composer.setToRecipients([Self.reportRecipient])
        composer.setSubject("Purgio Crash Report")
        composer.setMessageBody(report.summary, isHTML: false)
        for attachment in report.attachments {
            composer.addAttachmentData(attachment.data, mimeType: attachment.mimeType, fileName: attachment.fileName)
        }
        present(composer, animated: true)
    }

    /// No Mail account: hands the files to the share sheet (another mail app, Files, AirDrop).
    private func shareCrashReport(_ report: CrashReporter.Report) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("PurgioCrashReport", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var items: [Any] = [report.summary]
        for attachment in report.attachments {
            let url = folder.appendingPathComponent(attachment.fileName)
            if (try? attachment.data.write(to: url)) != nil {
                items.append(url)
            }
        }

        let share = UIActivityViewController(activityItems: items, applicationActivities: nil)
        share.completionWithItemsHandler = { _, completed, _, _ in
            guard completed else { return }
            AppLog.breadcrumb(.app, "crash report shared")
            CrashReporter.shared.discardPendingReport()
        }
        share.popoverPresentationController?.sourceView = view
        present(share, animated: true)
    }

    func mailComposeController(
        _ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?
    ) {
        // Sent or saved as a draft: the report is out of the app. Cancelled or failed: it's offered again next launch.
        if result == .sent || result == .saved {
            AppLog.breadcrumb(.app, "crash report mailed")
            CrashReporter.shared.discardPendingReport()
        }
        controller.dismiss(animated: true)
    }
}
