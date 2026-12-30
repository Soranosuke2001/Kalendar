//
//  CustomerSupportTests.swift
//  KalendarTests
//

import Foundation
import Testing
@testable import Kalendar

@MainActor
struct CustomerSupportTests {
    @Test func defaultFAQItemsContainFiveCompleteUniqueEntries() {
        let items = FAQItem.defaultItems
        #expect(items.count == 5)

        let ids = Set(items.map(\.id))
        #expect(ids.count == 5)

        for item in items {
            #expect(!item.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!item.question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!item.answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @Test func supportTopicsExposeExpectedCategories() {
        let topics = SupportTopic.allCases
        #expect(topics.count == 6)
        #expect(topics.contains(.bugReport))
        #expect(topics.contains(.featureRequest))
        #expect(topics.contains(.calendarSync))
        #expect(topics.contains(.remindersAndRecurrence))
        #expect(topics.contains(.accountAndBilling))
        #expect(topics.contains(.generalQuestion))
        #expect(Set(topics.map(\.id)).count == topics.count)
    }

    @Test func supportSubmissionFormatsSubjectBodyAndMailtoURL() throws {
        let submission = SupportSubmission(
            recipientEmail: "help@example.com",
            topic: .calendarSync,
            details: "  Events from my iCloud calendar are not refreshing.  \n"
        )

        #expect(submission.canSubmit == true)
        #expect(submission.trimmedDetails == "Events from my iCloud calendar are not refreshing.")
        #expect(submission.subject == "[Kalendar Support] Calendar Sync & Permissions")

        let plainBody = submission.formattedBody()
        #expect(plainBody == "Category: Calendar Sync & Permissions\n\nEvents from my iCloud calendar are not refreshing.")

        let bodyWithMetadata = submission.formattedBody(appVersion: "1.2 (42)", osVersion: "iOS 26.5")
        #expect(bodyWithMetadata.contains("Category: Calendar Sync & Permissions"))
        #expect(bodyWithMetadata.contains("Events from my iCloud calendar are not refreshing."))
        #expect(bodyWithMetadata.contains("App Version: 1.2 (42)"))
        #expect(bodyWithMetadata.contains("iOS Version: iOS 26.5"))

        let url = try #require(submission.mailtoURL(appVersion: "1.2", osVersion: "iOS 26.5"))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "mailto")
        #expect(components.path == "help@example.com")
        let queryMap = Dictionary(
            uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") }
        )
        #expect(queryMap["subject"] == "[Kalendar Support] Calendar Sync & Permissions")
        #expect(queryMap["body"]?.contains("Events from my iCloud calendar are not refreshing.") == true)
    }

    @Test func supportSubmissionRejectsBlankDetails() {
        let empty = SupportSubmission(topic: .bugReport, details: "")
        let whitespace = SupportSubmission(topic: .bugReport, details: "   \n\t  ")

        #expect(empty.canSubmit == false)
        #expect(whitespace.canSubmit == false)
    }

    @Test func viewModelValidatesDetailsAndLoadingState() {
        let viewModel = SupportFormViewModel()
        #expect(viewModel.topic == .bugReport)
        #expect(viewModel.details.isEmpty)
        #expect(viewModel.canSubmit == false)

        viewModel.details = "   \n "
        #expect(viewModel.canSubmit == false)

        viewModel.details = "Crash when opening Week view"
        #expect(viewModel.canSubmit == true)

        viewModel.isLoadingAttachments = true
        #expect(viewModel.canSubmit == false)

        viewModel.isLoadingAttachments = false
        #expect(viewModel.canSubmit == true)
    }

    @Test func viewModelEnforcesAttachmentLimitAndSupportsRemovalAndReset() {
        let viewModel = SupportFormViewModel(maxAttachments: 3, recipientEmail: "support@kalendar.app")
        #expect(viewModel.remainingAttachmentSlots == 3)
        #expect(viewModel.canAddMoreAttachments == true)

        let firstBatch = (1...2).map {
            SupportAttachment(filename: "img-\($0).jpg", data: Data([UInt8($0)]))
        }
        let addedFirst = viewModel.addAttachments(firstBatch)
        #expect(addedFirst == 2)
        #expect(viewModel.attachments.count == 2)
        #expect(viewModel.remainingAttachmentSlots == 1)

        let overflowBatch = (3...5).map {
            SupportAttachment(filename: "img-\($0).jpg", data: Data([UInt8($0)]))
        }
        let addedSecond = viewModel.addAttachments(overflowBatch)
        #expect(addedSecond == 1)
        #expect(viewModel.attachments.count == 3)
        #expect(viewModel.remainingAttachmentSlots == 0)
        #expect(viewModel.canAddMoreAttachments == false)

        let removedID = viewModel.attachments[1].id
        viewModel.removeAttachment(id: removedID)
        #expect(viewModel.attachments.count == 2)
        #expect(viewModel.remainingAttachmentSlots == 1)
        #expect(viewModel.attachments.map(\.filename) == ["img-1.jpg", "img-3.jpg"])

        viewModel.topic = .featureRequest
        viewModel.details = "Please add Year view"
        let submission = viewModel.makeSubmission()
        #expect(submission.recipientEmail == "support@kalendar.app")
        #expect(submission.topic == .featureRequest)
        #expect(submission.details == "Please add Year view")
        #expect(submission.attachments.count == 2)

        viewModel.reset()
        #expect(viewModel.topic == .bugReport)
        #expect(viewModel.details.isEmpty)
        #expect(viewModel.attachments.isEmpty)
        #expect(viewModel.attachmentErrorMessage == nil)
    }

    @Test func viewModelGeneratesUniqueAttachmentFilenamesAcrossRemovalsAndResets() {
        let viewModel = SupportFormViewModel()
        let first = SupportAttachment(
            filename: viewModel.nextAttachmentFilename(),
            data: Data([1])
        )
        let second = SupportAttachment(
            filename: viewModel.nextAttachmentFilename(),
            data: Data([2])
        )
        viewModel.addAttachments([first, second])
        viewModel.removeAttachment(id: first.id)

        let thirdName = viewModel.nextAttachmentFilename(fileExtension: "png")
        #expect(first.filename == "attachment-1.jpg")
        #expect(second.filename == "attachment-2.jpg")
        #expect(thirdName == "attachment-3.png")

        viewModel.reset()
        #expect(viewModel.nextAttachmentFilename() == "attachment-1.jpg")
    }
}
