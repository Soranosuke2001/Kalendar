//
//  SupportFormView.swift
//  Kalendar
//

import MessageUI
import PhotosUI
import SwiftUI
import UIKit

struct SupportFormView: View {
    private struct MailComposerSheetItem: Identifiable {
        let id = UUID()
        let submission: SupportSubmission
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    let isLoggedIn: Bool
    var appearance: AppAppearance = .system

    @State private var viewModel = SupportFormViewModel()
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var mailComposerSheet: MailComposerSheetItem?
    @State private var pendingMailResult: Result<MFMailComposeResult, Error>?
    @State private var fallbackSubmission: SupportSubmission?
    @State private var isShowingSentConfirmation = false
    @State private var mailErrorMessage: String?

    private var appVersionString: String? {
        let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        switch (shortVersion, buildNumber) {
        case let (version?, build?):
            return "\(version) (\(build))"
        case let (version?, nil):
            return version
        default:
            return nil
        }
    }

    private var osVersionString: String {
        "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoggedIn {
                    supportFormContent
                } else {
                    loginRequiredContent
                }
            }
            .navigationTitle("Contact Support")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .sheet(
                item: $mailComposerSheet,
                onDismiss: {
                    if let result = pendingMailResult {
                        pendingMailResult = nil
                        handleMailResult(result)
                    }
                }
            ) { item in
                MailComposerView(
                    submission: item.submission,
                    appVersion: appVersionString,
                    osVersion: osVersionString
                ) { result in
                    pendingMailResult = result
                    mailComposerSheet = nil
                }
                .preferredColorScheme(appearance.colorScheme)
            }
            .alert(
                "Mail Not Configured",
                isPresented: Binding(
                    get: { fallbackSubmission != nil },
                    set: { isPresented in
                        if !isPresented {
                            fallbackSubmission = nil
                        }
                    }
                ),
                presenting: fallbackSubmission
            ) { submission in
                if let url = submission.mailtoURL(
                    appVersion: appVersionString,
                    osVersion: osVersionString
                ) {
                    Button("Open Mail App") {
                        openURL(url)
                        fallbackSubmission = nil
                    }
                }
                Button("Copy Support Email") {
                    UIPasteboard.general.string = submission.recipientEmail
                    fallbackSubmission = nil
                }
                Button("Cancel", role: .cancel) {
                    fallbackSubmission = nil
                }
            } message: { submission in
                if submission.attachments.isEmpty {
                    Text("Apple Mail is not set up on this device. You can open your default mail app or send an email directly to \(submission.recipientEmail).")
                } else {
                    Text("Apple Mail is not set up on this device. You can open your default mail app or email \(submission.recipientEmail) directly. Note: image attachments will need to be re-attached in your mail app.")
                }
            }
            .alert("Support Request Sent", isPresented: $isShowingSentConfirmation) {
                Button("Done") {
                    dismiss()
                }
            } message: {
                Text("Thanks for reaching out. We'll get back to you as soon as possible.")
            }
            .alert(
                "Unable to Send Email",
                isPresented: Binding(
                    get: { mailErrorMessage != nil },
                    set: { isPresented in
                        if !isPresented {
                            mailErrorMessage = nil
                        }
                    }
                )
            ) {
                Button("OK", role: .cancel) {
                    mailErrorMessage = nil
                }
            } message: {
                Text(LocalizedStringKey(mailErrorMessage ?? "An unknown error occurred while sending your request."))
            }
        }
        .preferredColorScheme(appearance.colorScheme)
    }

    private var loginRequiredContent: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 56))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text("Log In Required")
                    .font(.title3.weight(.semibold))

                Text("Please log in to your account to submit a support request.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            VStack(spacing: 8) {
                Button {
                    // Login flow is not yet implemented.
                } label: {
                    Text("Log In")
                        .frame(maxWidth: 220)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .controlSize(.large)
                .disabled(true)

                Text("Login is coming soon.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var supportFormContent: some View {
        Form {
            Section("Topic") {
                Picker("Category", selection: $viewModel.topic) {
                    ForEach(SupportTopic.allCases) { topic in
                        Text(topic.localizedTitle).tag(topic)
                    }
                }
                .pickerStyle(.menu)
            }

            Section("Details") {
                ZStack(alignment: .topLeading) {
                    if viewModel.details.isEmpty {
                        Text("Describe your issue, steps to reproduce, or feature idea...")
                            .foregroundStyle(.tertiary)
                            .padding(.top, 8)
                            .padding(.leading, 4)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $viewModel.details)
                        .frame(minHeight: 160)
                        .accessibilityLabel("Support request details")
                }
            }

            Section {
                HStack {
                    PhotosPicker(
                        selection: $selectedPhotoItems,
                        maxSelectionCount: max(1, viewModel.remainingAttachmentSlots),
                        matching: .images
                    ) {
                        Label("Attach Images", systemImage: "photo.on.rectangle.angled")
                    }
                    .disabled(!viewModel.canAddMoreAttachments || viewModel.isLoadingAttachments)

                    Spacer()

                    if viewModel.isLoadingAttachments {
                        ProgressView()
                    } else {
                        Text("\(viewModel.attachments.count) / \(viewModel.maxAttachments)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if let errorMessage = viewModel.attachmentErrorMessage {
                    Text(LocalizedStringKey(errorMessage))
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                if !viewModel.attachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(viewModel.attachments) { attachment in
                                attachmentThumbnail(for: attachment)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            } header: {
                Text("Attachments")
            } footer: {
                Text("Attach up to \(viewModel.maxAttachments) screenshots or photos to help us understand the issue.")
            }

            Section {
                Button {
                    submitSupportRequest()
                } label: {
                    Text("Send Support Request")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .controlSize(.large)
                .disabled(!viewModel.canSubmit)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                Text("Submissions are sent to \(viewModel.recipientEmail).")
            }
        }
        .onChange(of: selectedPhotoItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            let itemsToLoad = newItems
            selectedPhotoItems = []
            Task {
                await loadSelectedPhotos(itemsToLoad)
            }
        }
    }

    private func attachmentThumbnail(for attachment: SupportAttachment) -> some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let uiImage = UIImage(data: attachment.data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color(.secondarySystemFill)
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 76, height: 76)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color(.separator), lineWidth: 0.5)
            )

            Button {
                viewModel.removeAttachment(id: attachment.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .black.opacity(0.7))
            }
            .buttonStyle(.plain)
            .offset(x: 6, y: -6)
            .accessibilityLabel("Remove \(attachment.filename)")
        }
        .padding(.top, 6)
        .padding(.trailing, 6)
    }

    private func loadSelectedPhotos(_ items: [PhotosPickerItem]) async {
        viewModel.isLoadingAttachments = true
        viewModel.attachmentErrorMessage = nil
        defer { viewModel.isLoadingAttachments = false }

        var loaded: [SupportAttachment] = []
        var failedCount = 0

        for item in items {
            do {
                guard let rawData = try await item.loadTransferable(type: Data.self) else {
                    failedCount += 1
                    continue
                }

                let processed = await Task.detached(priority: .userInitiated) {
                    SupportImageProcessor.process(rawData: rawData)
                }.value

                if let processed {
                    loaded.append(
                        SupportAttachment(
                            filename: viewModel.nextAttachmentFilename(fileExtension: processed.fileExtension),
                            mimeType: processed.mimeType,
                            data: processed.data
                        )
                    )
                } else {
                    failedCount += 1
                }
            } catch {
                failedCount += 1
            }
        }

        if !loaded.isEmpty {
            viewModel.addAttachments(loaded)
        }
        if failedCount > 0 {
            viewModel.attachmentErrorMessage = "Some selected images could not be loaded."
        }
    }

    private func submitSupportRequest() {
        let submission = viewModel.makeSubmission()
        guard submission.canSubmit else { return }

        if MailComposerView.canSendMail {
            mailComposerSheet = MailComposerSheetItem(submission: submission)
        } else {
            fallbackSubmission = submission
        }
    }

    private func handleMailResult(_ result: Result<MFMailComposeResult, Error>) {
        switch result {
        case .success(.sent):
            viewModel.reset()
            isShowingSentConfirmation = true
        case .success(.saved), .success(.cancelled):
            break
        case .success(.failed):
            mailErrorMessage = "Your email could not be sent. Please try again."
        case .success:
            break
        case .failure(let error):
            mailErrorMessage = error.localizedDescription
        }
    }
}

private nonisolated struct ProcessedSupportImage: Sendable {
    let data: Data
    let fileExtension: String
    let mimeType: String
}

private nonisolated enum SupportImageProcessor {
    static func process(
        rawData: Data,
        maxDimension: CGFloat = 2048,
        compressionQuality: CGFloat = 0.85
    ) -> ProcessedSupportImage? {
        guard let sourceImage = UIImage(data: rawData) else {
            return nil
        }

        let normalizedImage = downscaleIfNeeded(sourceImage, maxDimension: maxDimension)
        if let jpegData = normalizedImage.jpegData(compressionQuality: compressionQuality) {
            return ProcessedSupportImage(
                data: jpegData,
                fileExtension: "jpg",
                mimeType: "image/jpeg"
            )
        }
        if let pngData = normalizedImage.pngData() {
            return ProcessedSupportImage(
                data: pngData,
                fileExtension: "png",
                mimeType: "image/png"
            )
        }
        return nil
    }

    private static func downscaleIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longestSide = max(size.width, size.height)
        guard longestSide > maxDimension, longestSide > 0 else {
            return image
        }

        let scaleFactor = maxDimension / longestSide
        let targetSize = CGSize(
            width: floor(size.width * scaleFactor),
            height: floor(size.height * scaleFactor)
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

#Preview("Logged Out") {
    SupportFormView(isLoggedIn: false)
}

#Preview("Logged In") {
    SupportFormView(isLoggedIn: true)
}
