// Screens/LibraryScreen.swift
// Tab 4: Library -- Clients + Products + Business profiles.
// Segmented picker at top to switch between the three.

import SwiftUI

struct LibraryScreen: View {
    @State private var activeTab = 0
    @State private var clients: [Client] = []
    @State private var products: [Product] = []
    @State private var invoices: [Invoice] = []
    @State private var isLoading = true
    @State private var searchText = ""
    @State private var showAddClient = false
    @State private var showAddProduct = false
    @State private var defaultCurrencySymbol = "$"
    @State private var businessProfiles: [BusinessProfile] = []
    @State private var showBusinessProfile = false
    @State private var editProfileIndex: Int? = nil

    var auth = AuthManager.shared

    private var profileLimit: Int { auth.limits?.businessProfiles ?? 1 }
    private var canAddProfile: Bool { businessProfiles.count < profileLimit }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $activeTab) {
                Text("Clients").tag(0)
                Text("Products").tag(1)
                Text("Business").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)

            if activeTab == 2 {
                businessTab
            } else {
                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.Colors.textSecondary)
                    TextField(activeTab == 0 ? "Search clients…" : "Search products…", text: $searchText)
                        .autocorrectionDisabled()
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
                .padding(.horizontal, 16).padding(.vertical, 8)

                Divider()

                if isLoading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if activeTab == 0 {
                    clientsList
                } else {
                    productsList
                }
            }
        }
        .navigationTitle("Library")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if activeTab == 0 {
                    Button { showAddClient = true } label: { Image(systemName: "plus") }
                } else if activeTab == 1 {
                    Button { showAddProduct = true } label: { Image(systemName: "plus") }
                }
            }
        }
        .task { await loadData() }
        .refreshable { await loadData() }
        .sheet(isPresented: $showAddClient, onDismiss: { Task { await refreshClients() } }) {
            ClientFormSheet(clients: $clients, editing: nil)
        }
        .sheet(isPresented: $showAddProduct, onDismiss: { Task { await refreshProducts() } }) {
            ProductFormSheet(products: $products, editing: nil, currencySymbol: defaultCurrencySymbol)
        }
        .navigationDestination(isPresented: $showBusinessProfile) {
            BusinessProfileScreen()
        }
        .onChange(of: activeTab) { _, _ in searchText = "" }
        .onChange(of: showBusinessProfile) { _, isShowing in
            if !isShowing { Task { await refreshBusinessProfiles() } }
        }
    }

    // MARK: - Business Tab

    private var businessTab: some View {
        ScrollView {
            VStack(spacing: 12) {
                if businessProfiles.isEmpty && !isLoading {
                    emptyState(
                        icon: "building.2",
                        title: "No business profile",
                        message: "Set up your business info to start creating invoices.",
                        buttonTitle: "Set Up Profile"
                    ) {
                        Task { await createNewProfile() }
                    }
                } else {
                    ForEach(Array(businessProfiles.enumerated()), id: \.element.publicId) { index, profile in
                        businessCard(profile: profile, index: index)
                    }
                }

                // Add profile hint (when they have profiles but can add more)
                if !businessProfiles.isEmpty && canAddProfile {
                    Button { Task { await createNewProfile() } } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Theme.Colors.brand)
                            Text("Add Business Profile")
                                .appText(.detail, color: Theme.Colors.brand)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.Colors.brandSoft, in: RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous).stroke(Theme.Colors.stroke, lineWidth: 1))
                    }
                    .padding(.horizontal, 16)
                }

                // Tier limit note
                if !canAddProfile && businessProfiles.count > 0 {
                    Text("Your plan allows up to \(profileLimit) business profile\(profileLimit == 1 ? "" : "s").")
                        .appText(.caption)
                        .padding(.top, 4)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
    }

    private func businessCard(profile: BusinessProfile, index: Int) -> some View {
        Button { showBusinessProfile = true } label: {
            HStack(spacing: 14) {
                // Logo or avatar
                Group {
                    if let logo = profile.logo, !logo.isEmpty, let img = imageFromBase64(logo) {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        ZStack {
                            Circle().fill(avatarColor(for: profile.companyName.isEmpty ? "BP" : profile.companyName))
                            Text(avatarInitials(profile.companyName.isEmpty ? "BP" : profile.companyName))
                                .appText(.label, color: Theme.Colors.onBrand)
                        }
                    }
                }
                .frame(width: 44, height: 44)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile.displayName)
                            .appText(.bodyStrong)
                        if profile.isDefault {
                            Text("Default")
                                .appText(.label, color: Theme.Colors.brand)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Theme.Colors.brandSoft, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                    if !profile.email.isEmpty {
                        Text(profile.email)
                            .appText(.caption)
                    }
                    if !profile.formattedAddress.isEmpty {
                        Text(profile.formattedAddress)
                            .appText(.caption, color: Theme.Colors.textTertiary).lineLimit(1)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption).foregroundStyle(Theme.Colors.textTertiary)
            }
            .padding(14)
            .themeCard(radius: Theme.Radius.m)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if !profile.isDefault {
                Button {
                    Task { await setDefaultProfile(profile) }
                } label: {
                    Label("Set as Default", systemImage: "star")
                }
            } else {
                Label("Default Profile", systemImage: "star.fill")
            }

            if businessProfiles.count > 1 {
                Divider()
                Button(role: .destructive) {
                    Task { await deleteProfile(profile) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
        .padding(.horizontal, 16)
    }

    /// Decode a base64 data URI to UIImage for logo display
    private func imageFromBase64(_ dataURI: String) -> UIImage? {
        guard let commaIndex = dataURI.firstIndex(of: ",") else { return nil }
        let base64String = String(dataURI[dataURI.index(after: commaIndex)...])
        guard let data = Data(base64Encoded: base64String) else { return nil }
        return UIImage(data: data)
    }

    // MARK: - Business Profile Actions

    private func createNewProfile() async {
        do {
            let created = try await APIClient.shared.request(
                BusinessProfile.self, method: "POST",
                path: "/accounts/business-profiles/",
                body: ["company_name": ""]
            )
            await MainActor.run {
                businessProfiles.append(created)
                showBusinessProfile = true
            }
        } catch {
            // Silently fail -- profile limit check on backend will return error
        }
    }

    private func setDefaultProfile(_ profile: BusinessProfile) async {
        do {
            let _ = try await APIClient.shared.request(
                BusinessProfile.self, method: "PUT",
                path: "/accounts/business-profiles/\(profile.publicId)/",
                body: ["is_default": true]
            )
            await refreshBusinessProfiles()
        } catch {
            // Silently fail
        }
    }

    private func deleteProfile(_ profile: BusinessProfile) async {
        guard businessProfiles.count > 1 else { return }
        do {
            try await APIClient.shared.requestNoContent(
                method: "DELETE",
                path: "/accounts/business-profiles/\(profile.publicId)/"
            )
            await MainActor.run {
                businessProfiles.removeAll { $0.publicId == profile.publicId }
            }
        } catch {
            // Silently fail
        }
    }

    // MARK: - Clients List

    private var filteredClients: [Client] {
        if searchText.isEmpty { return clients }
        let q = searchText.lowercased()
        return clients.filter {
            $0.companyName.lowercased().contains(q) ||
            $0.contactName.lowercased().contains(q) ||
            $0.email.lowercased().contains(q) ||
            $0.phone.lowercased().contains(q) ||
            $0.city.lowercased().contains(q) ||
            $0.country.lowercased().contains(q)
        }
    }

    private var clientsList: some View {
        Group {
            if filteredClients.isEmpty {
                emptyState(
                    icon: "person.2",
                    title: searchText.isEmpty ? "No clients yet" : "No results",
                    message: searchText.isEmpty ? "Add your first client to start invoicing." : "Try a different search term.",
                    buttonTitle: searchText.isEmpty ? "Add Client" : nil
                ) { showAddClient = true }
            } else {
                List {
                    ForEach(filteredClients) { client in
                        NavigationLink {
                            ClientDetailScreen(clientId: client.publicId, allInvoices: invoices)
                        } label: {
                            clientRow(client)
                        }
                    }
                    .onDelete { indexSet in deleteClients(at: indexSet) }
                }
                .listStyle(.plain)
            }
        }
    }

    private func clientRow(_ client: Client) -> some View {
        let stats = clientStats(for: client)
        return HStack(spacing: 12) {
            ZStack {
                Circle().fill(avatarColor(for: client.displayName))
                Text(avatarInitials(client.displayName))
                    .appText(.label, color: Theme.Colors.onBrand)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(client.displayName)
                    .appText(.bodyStrong).lineLimit(1)
                HStack(spacing: 6) {
                    if stats.invoiceCount > 0 {
                        Text("\(stats.invoiceCount) inv.")
                            .appText(.caption)
                    }
                    if !client.email.isEmpty {
                        Text(client.email)
                            .appText(.caption).lineLimit(1)
                    }
                }
            }

            Spacer()

            if stats.totalPaid > 0 {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(defaultCurrencySymbol)\(String(format: "%.0f", stats.totalPaid))")
                        .appText(.detail, color: Theme.Colors.success).fontWeight(.semibold)
                    Text("lifetime").appText(.caption)
                }
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Products List

    private var filteredProducts: [Product] {
        if searchText.isEmpty { return products }
        let q = searchText.lowercased()
        return products.filter {
            $0.name.lowercased().contains(q) ||
            $0.description.lowercased().contains(q)
        }
    }

    @State private var editingProduct: Product? = nil

    private var productsList: some View {
        Group {
            if filteredProducts.isEmpty {
                emptyState(
                    icon: "archivebox",
                    title: searchText.isEmpty ? "No saved products" : "No results",
                    message: searchText.isEmpty ? "Save your services and products for faster invoicing." : "Try a different search term.",
                    buttonTitle: searchText.isEmpty ? "Add Product" : nil
                ) { showAddProduct = true }
            } else {
                List {
                    ForEach(filteredProducts) { product in
                        Button { editingProduct = product } label: {
                            productRow(product)
                        }
                    }
                    .onDelete { indexSet in deleteProducts(at: indexSet) }
                }
                .listStyle(.plain)
                .sheet(item: $editingProduct, onDismiss: { Task { await refreshProducts() } }) { product in
                    ProductFormSheet(products: $products, editing: product, currencySymbol: defaultCurrencySymbol)
                }
            }
        }
    }

    private func productRow(_ product: Product) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(avatarColor(for: product.name))
                Text(avatarInitials(product.name))
                    .appText(.label, color: Theme.Colors.onBrand)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(product.name)
                    .appText(.bodyStrong).lineLimit(1)
                if !product.description.isEmpty {
                    Text(product.description)
                        .appText(.caption).lineLimit(1)
                }
            }

            Spacer()

            Text("\(defaultCurrencySymbol)\(product.defaultPrice)")
                .appText(.detail, color: Theme.Colors.textPrimary).fontWeight(.semibold)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Empty State

    private func emptyState(icon: String, title: String, message: String, buttonTitle: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: icon).font(.system(size: 44)).foregroundStyle(Theme.Colors.textTertiary)
            Text(title).appText(.headline)
            Text(message).appText(.detail)
                .multilineTextAlignment(.center).padding(.horizontal, 32)
            if let buttonTitle {
                Button(buttonTitle) { action() }
                    .buttonStyle(.primary)
                    .padding(.horizontal, 48)
                    .padding(.top, 4)
            }
            Spacer()
        }
    }

    // MARK: - Client Stats

    private func clientStats(for client: Client) -> (invoiceCount: Int, totalPaid: Double) {
        let matched = invoices.filter { inv in
            (inv.clientSnapshot["company_name"]?.stringValue == client.companyName && !client.companyName.isEmpty) ||
            (inv.clientSnapshot["contact_name"]?.stringValue == client.contactName && !client.contactName.isEmpty)
        }
        let paid = matched.filter { $0.status == "paid" }.compactMap { Double($0.total) }.reduce(0, +)
        return (matched.count, paid)
    }

    // MARK: - Avatar Helpers

    private func avatarInitials(_ name: String) -> String {
        let words = name.split(separator: " ")
        if words.count >= 2 { return "\(words[0].prefix(1))\(words[1].prefix(1))".uppercased() }
        return String(name.prefix(2)).uppercased()
    }

    private func avatarColor(for name: String) -> Color {
        let colors: [Color] = [.blue, .purple, .orange, .green, .pink, .teal, .indigo]
        return colors[abs(name.hashValue) % colors.count]
    }

    // MARK: - Data Loading

    private func loadData() async {
        isLoading = clients.isEmpty && products.isEmpty
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await refreshClients() }
            group.addTask { await refreshProducts() }
            group.addTask { await refreshInvoices() }
            group.addTask { await refreshBusinessProfiles() }
            group.addTask { await loadCurrencySymbol() }
        }
        await MainActor.run { isLoading = false }
    }

    private func refreshClients() async {
        if let fetched = try? await APIClient.shared.request([Client].self, method: "GET", path: "/accounts/clients/") {
            await MainActor.run { clients = fetched }
        }
    }

    private func refreshProducts() async {
        if let fetched = try? await APIClient.shared.request([Product].self, method: "GET", path: "/invoices/products/") {
            await MainActor.run { products = fetched }
        }
    }

    private func refreshInvoices() async {
        if let response = try? await APIClient.shared.request(InvoiceListResponse.self, method: "GET", path: "/invoices/") {
            await MainActor.run { invoices = response.results }
        }
    }

    private func refreshBusinessProfiles() async {
        if let fetched = try? await APIClient.shared.request([BusinessProfile].self, method: "GET", path: "/accounts/business-profiles/") {
            await MainActor.run { businessProfiles = fetched }
        }
    }

    private func loadCurrencySymbol() async {
        if let profiles = try? await APIClient.shared.request([BusinessProfile].self, method: "GET", path: "/accounts/business-profiles/"),
           let bp = profiles.first,
           let currencies = try? await APIClient.shared.request([Currency].self, method: "GET", path: "/invoices/currencies/"),
           let match = currencies.first(where: { $0.code == bp.defaultCurrency }) {
            await MainActor.run { defaultCurrencySymbol = match.symbol }
        }
    }

    // MARK: - Delete

    private func deleteClients(at offsets: IndexSet) {
        let toDelete = offsets.map { filteredClients[$0] }
        for client in toDelete {
            Task {
                try? await APIClient.shared.requestNoContent(method: "DELETE", path: "/accounts/clients/\(client.publicId)/")
                await MainActor.run { clients.removeAll { $0.publicId == client.publicId } }
            }
        }
    }

    private func deleteProducts(at offsets: IndexSet) {
        let toDelete = offsets.map { filteredProducts[$0] }
        for product in toDelete {
            Task {
                try? await APIClient.shared.requestNoContent(method: "DELETE", path: "/invoices/products/\(product.publicId)/")
                await MainActor.run { products.removeAll { $0.publicId == product.publicId } }
            }
        }
    }
}
