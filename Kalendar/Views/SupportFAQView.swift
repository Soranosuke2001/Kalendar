//
//  SupportFAQView.swift
//  Kalendar
//

import SwiftUI

struct SupportFAQView: View {
    @Environment(\.dismiss) private var dismiss
    let items: [FAQItem]

    @State private var expandedItemIDs: Set<String> = []

    init(items: [FAQItem] = FAQItem.defaultItems) {
        self.items = items
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(items) { item in
                        DisclosureGroup(isExpanded: binding(for: item.id)) {
                            Text(LocalizedStringKey(item.answer))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 6)
                        } label: {
                            Text(LocalizedStringKey(item.question))
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                                .padding(.vertical, 2)
                        }
                    }
                } header: {
                    Text("Frequently Asked Questions")
                } footer: {
                    Text("Tap any question to view the answer.")
                }
            }
            .navigationTitle("FAQ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                }
            }
        }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { expandedItemIDs.contains(id) },
            set: { isExpanded in
                if isExpanded {
                    expandedItemIDs.insert(id)
                } else {
                    expandedItemIDs.remove(id)
                }
            }
        )
    }
}

#Preview {
    SupportFAQView()
}
