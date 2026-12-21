// Screens/ClientPickerSheet.swift
// Bottom sheet to select an existing client or create a new one inline.

import SwiftUI

struct ClientPickerSheet: View {
    @Binding var clients: [Client]
    @Binding var selected: Client?
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var showNewClient = false
    @State private var newCompanyName = ""
    @State private var newContactName = ""
    @State private var newEmail = ""
    @State private var newPhone = ""
    @State private var isSaving = false
    @State private var errorMessage = ""

    private var hasNewClientInput: Bool {
        showNewClient && !(newCompanyName + newContactName + newEmail + newPhone).isEmpty
    }

    private var filteredClients: [Client] {
        if searchText.isEmpty { return clients }
        let q = searchText.lowercased()
        return clients.filter {
            $0.companyName.lowercased().contains(q) ||
            $0.contactName.lowercased().contains(q) ||
            $0.email.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            // One scroll view for search, new-client form and list, so a drag anywhere
            // scrolls (and closes the keyboard) instead of dismissing the sheet.
            ScrollView {
            VStack(spacing: 0) {
                // Search
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.Colors.textSecondary)
                    TextField("Search clients…", text: $searchText).autocorrectionDisabled()
                }
                .themeInput(compact: true)   // Theme.Input
                .padding(.horizontal, 16).padding(.top, 8)

                // New client toggle
                if showNewClient {
                    newClientForm.padding(16)
                } else {
                    Button {
                        withAnimation { showNewClient = true }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill").foregroundStyle(Theme.Colors.brand)
                            Text("New Client").appText(.bodyStrong)
                            Spacer()
                        }
                        .padding(12)
                    }
                    .padding(.horizontal, 16).padding(.top, 8)
                }

                Divider().padding(.top, 8)

                // Client list
                if filteredClients.isEmpty && !showNewClient {  // U24: no "No clients found" under the new-client form
                    VStack(spacing: 8) {
                        Text("No clients found").appText(.detail)
                        if !searchText.isEmpty {
                            Text("Try a different search or create a new client.")
                                .appText(.caption, color: Theme.Colors.textTertiary)
                        }
                    }
                    .padding(.top, 40)
                } else {
                    VStack(spacing: 0) {
                        ForEach(filteredClients) { client in
                            clientRow(client)
                            if client.id != filteredClients.last?.id {
                                Divider().padding(.leading, 16)
                            }
                        }
                    }
                }
            }
            }
            .scrollBounceBehavior(.always)
            .formKeyboard()  // Theme.swift: close on scroll + Done key
            // Don't lose a half-typed new client to a stray swipe.
            .interactiveDismissDisabled(hasNewClientInput)
            .navigationTitle("Select Client")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .themeSheet()   // Theme.swift: solid background so inputs stay visible
    }

    // MARK: - Client Row (full width tappable)
    private func clientRow(_ client: Client) -> some View {
        Button {
            selected = client
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "person.circle.fill")
                    .font(.title3).foregroundStyle(Theme.Colors.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(client.displayName)
                        .appText(.body)
                    if !client.email.isEmpty {
                        Text(client.email)
                            .appText(.caption)
                    }
                }
                Spacer()
                if selected?.publicId == client.publicId {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.Colors.brand)
                }
            }
            .padding(.vertical, 14).padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - New Client Form

    private var newClientForm: some View {
        VStack(spacing: 12) {
            HStack {
                Text("New Client").appText(.bodyStrong)
                Spacer()
                Button { withAnimation { showNewClient = false } } label: {
                    Image(systemName: "xmark").font(.caption).foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            StyledFormField("Company Name", text: $newCompanyName, placeholder: "Company name")
            StyledFormField("Contact Name", text: $newContactName, placeholder: "Contact person")
            StyledFormField("Email", text: $newEmail, placeholder: "client@email.com", keyboard: .emailAddress, autocap: .never)
            StyledFormField("Phone", text: $newPhone, placeholder: Locale.current.region?.identifier == "NL" ? "06 12345678" : "Phone number", keyboard: .phonePad)

            if !errorMessage.isEmpty {
                InlineBanner(message: errorMessage, style: .error)
            }

            ButtonPrimary(
                title: "Save & Select",
                isLoading: isSaving,
                isDisabled: newCompanyName.isEmpty && newContactName.isEmpty
            ) {
                saveNewClient()
            }
        }
        .padding(16)
        // Outline instead of a grey card, so the filled inputs stay visible.
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous)
            .stroke(Theme.Colors.stroke, lineWidth: 1))
    }

    private func saveNewClient() {
        isSaving = true; errorMessage = ""
        Task {
            do {
                let client = try await APIClient.shared.request(
                    Client.self, method: "POST", path: "/accounts/clients/",
                    body: [
                        "company_name": newCompanyName, "contact_name": newContactName,
                        "email": newEmail, "phone": newPhone,
                    ]
                )
                await MainActor.run {
                    clients.insert(client, at: 0)
                    selected = client
                    isSaving = false
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = (error as? APIError)?.errorDescription ?? "Failed to create client"
                    isSaving = false
                }
            }
        }
    }
}
