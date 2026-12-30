//
//  MailComposerView.swift
//  Kalendar
//

import MessageUI
import SwiftUI

struct MailComposerView: UIViewControllerRepresentable {
    let submission: SupportSubmission
    let appVersion: String?
    let osVersion: String?
    let onFinish: (Result<MFMailComposeResult, Error>) -> Void

    static var canSendMail: Bool {
        MFMailComposeViewController.canSendMail()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients([submission.recipientEmail])
        controller.setSubject(submission.subject)
        controller.setMessageBody(
            submission.formattedBody(appVersion: appVersion, osVersion: osVersion),
            isHTML: false
        )

        for attachment in submission.attachments {
            controller.addAttachmentData(
                attachment.data,
                mimeType: attachment.mimeType,
                fileName: attachment.filename
            )
        }

        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        private let onFinish: (Result<MFMailComposeResult, Error>) -> Void

        init(onFinish: @escaping (Result<MFMailComposeResult, Error>) -> Void) {
            self.onFinish = onFinish
        }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            if let error {
                onFinish(.failure(error))
            } else {
                onFinish(.success(result))
            }
        }
    }
}
