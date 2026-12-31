//
//  CustomerSupport.swift
//  Kalendar
//

import Foundation
import SwiftUI

nonisolated enum SupportConfiguration {
    /// Replace with your production support email address before release.
    nonisolated static let recipientEmail = "support@kalendar.app"
    nonisolated static let maxAttachments = 5
}

struct FAQItem: Identifiable, Hashable {
    let id: String
    let question: String
    let answer: String

    static let defaultItems: [FAQItem] = [
        FAQItem(
            id: "apple-calendar-sync",
            question: "How does Kalendar sync with Apple Calendar?",
            answer: "Kalendar connects directly to your device's Calendar store via EventKit. Any events you create, edit, or delete sync automatically with iCloud, Google, Exchange, or local calendars already configured in iOS Settings."
        ),
        FAQItem(
            id: "read-only-events",
            question: "Why can't I edit or delete some events?",
            answer: "Some calendars—such as holiday calendars, subscribed feeds, or shared view-only calendars—are marked read-only by their provider. Kalendar lets you view their details, but editing and deleting are disabled for those calendars."
        ),
        FAQItem(
            id: "calendar-visibility",
            question: "How do I choose which calendars are visible?",
            answer: "Open Settings, go to Calendar Display, and tap Calendars. You can toggle individual calendars on or off, or use Hide All and Show All to quickly filter what appears across Month, Week, Day, and Search views."
        ),
        FAQItem(
            id: "reminders-and-recurrence",
            question: "How do reminders and recurring events work?",
            answer: "Reminders use native Apple Calendar alerts so notifications stay in sync across your Apple devices. You can pick preset or custom reminder times, and set up daily, weekly, monthly, or yearly repeating schedules when creating or editing an event."
        ),
        FAQItem(
            id: "customize-appearance",
            question: "Can I customize colors, start of week, and time format?",
            answer: "Yes. Open Settings to switch between System, Light, and Dark mode, customize date, holiday, and today highlight colors under Calendar Theme, and set your preferred Start of Week and 12-Hour or 24-Hour Time Format."
        )
    ]
}

enum SupportTopic: String, CaseIterable, Identifiable, Hashable {
    case bugReport = "Bug Report"
    case featureRequest = "Feature Request"
    case calendarSync = "Calendar Sync & Permissions"
    case remindersAndRecurrence = "Reminders & Recurrence"
    case accountAndBilling = "Account & Billing"
    case generalQuestion = "General Question"

    var id: String { rawValue }

    var localizedTitle: LocalizedStringKey {
        LocalizedStringKey(rawValue)
    }
}

struct SupportAttachment: Identifiable, Equatable {
    let id: UUID
    let filename: String
    let mimeType: String
    let data: Data

    init(
        id: UUID = UUID(),
        filename: String,
        mimeType: String = "image/jpeg",
        data: Data
    ) {
        self.id = id
        self.filename = filename
        self.mimeType = mimeType
        self.data = data
    }
}

struct SupportSubmission: Equatable {
    let recipientEmail: String
    let topic: SupportTopic
    let details: String
    let attachments: [SupportAttachment]

    init(
        recipientEmail: String = SupportConfiguration.recipientEmail,
        topic: SupportTopic,
        details: String,
        attachments: [SupportAttachment] = []
    ) {
        self.recipientEmail = recipientEmail
        self.topic = topic
        self.details = details
        self.attachments = attachments
    }

    var trimmedDetails: String {
        details.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSubmit: Bool {
        !trimmedDetails.isEmpty
    }

    var subject: String {
        "[Kalendar Support] \(topic.rawValue)"
    }

    func formattedBody(appVersion: String? = nil, osVersion: String? = nil) -> String {
        var lines: [String] = [
            "Category: \(topic.rawValue)",
            "",
            trimmedDetails
        ]

        var metadata: [String] = []
        if let appVersion, !appVersion.isEmpty {
            metadata.append("App Version: \(appVersion)")
        }
        if let osVersion, !osVersion.isEmpty {
            metadata.append("iOS Version: \(osVersion)")
        }

        if !metadata.isEmpty {
            lines.append("")
            lines.append("---")
            lines.append(contentsOf: metadata)
        }

        return lines.joined(separator: "\n")
    }

    func mailtoURL(appVersion: String? = nil, osVersion: String? = nil) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = recipientEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(
                name: "body",
                value: formattedBody(appVersion: appVersion, osVersion: osVersion)
            )
        ]
        return components.url
    }
}
