//
//  SupportFormViewModel.swift
//  Kalendar
//

import Foundation
import Observation

@MainActor
@Observable
final class SupportFormViewModel {
    var topic: SupportTopic = .bugReport
    var details: String = ""
    private(set) var attachments: [SupportAttachment] = []
    var isLoadingAttachments: Bool = false
    var attachmentErrorMessage: String?

    let maxAttachments: Int
    let recipientEmail: String
    private var nextAttachmentSequenceNumber: Int

    init(
        topic: SupportTopic = .bugReport,
        details: String = "",
        attachments: [SupportAttachment] = [],
        maxAttachments: Int = SupportConfiguration.maxAttachments,
        recipientEmail: String = SupportConfiguration.recipientEmail
    ) {
        self.topic = topic
        self.details = details
        self.maxAttachments = max(0, maxAttachments)
        self.recipientEmail = recipientEmail
        let clampedAttachments = Array(attachments.prefix(self.maxAttachments))
        self.attachments = clampedAttachments
        self.nextAttachmentSequenceNumber = clampedAttachments.count + 1
    }

    var canSubmit: Bool {
        !details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isLoadingAttachments
    }

    var remainingAttachmentSlots: Int {
        max(0, maxAttachments - attachments.count)
    }

    var canAddMoreAttachments: Bool {
        remainingAttachmentSlots > 0
    }

    func nextAttachmentFilename(fileExtension: String = "jpg") -> String {
        defer { nextAttachmentSequenceNumber += 1 }
        return "attachment-\(nextAttachmentSequenceNumber).\(fileExtension)"
    }

    @discardableResult
    func addAttachments(_ newAttachments: [SupportAttachment]) -> Int {
        let slots = remainingAttachmentSlots
        guard slots > 0 else { return 0 }
        let accepted = Array(newAttachments.prefix(slots))
        attachments.append(contentsOf: accepted)
        return accepted.count
    }

    func removeAttachment(id: UUID) {
        attachments.removeAll { $0.id == id }
    }

    func makeSubmission() -> SupportSubmission {
        SupportSubmission(
            recipientEmail: recipientEmail,
            topic: topic,
            details: details,
            attachments: attachments
        )
    }

    func reset() {
        topic = .bugReport
        details = ""
        attachments = []
        isLoadingAttachments = false
        attachmentErrorMessage = nil
        nextAttachmentSequenceNumber = 1
    }
}
