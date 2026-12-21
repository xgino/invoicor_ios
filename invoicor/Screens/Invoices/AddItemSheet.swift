// Screens/AddItemSheet.swift
// Bottom sheet to add a line item to an invoice.
// Two tabs: "Custom" (one-time item) and "Saved" (from saved products).

import SwiftUI

struct AddItemSheet: View {
    let currencySymbol: String
    let onAdd: (LocalItem) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var activeTab = 0
    @State private var name = ""
    @State private var description = ""
    @State private var quantity = "1"
    @State private var unitPrice = ""
    @State private var saveAsProduct = false

    @State private var products: [Product] = []
    @State private var isLoadingProducts = true
    @State private var searchText = ""
    @State private var isSavingProduct = false
    @State private var errorMessage = ""

    // Track if the current item came from a saved product
    @State private var selectedProductId: String? = nil

    private var amount: Double {
        (Double(quantity) ?? 0) * (Double(unitPrice) ?? 0)
    }

    private var isValid: Bool {
        !name.isEmpty && (Double(unitPrice) ?? 0) > 0
    }

    /// True when the user has modified the item away from the saved product it came from
    private var isModifiedFromSaved: Bool {
        guard let productId = selectedProductId,
              let original = products.first(where: { $0.publicId == productId }) else {
            // No saved product selected -- it's a fresh custom item
            return false
        }
        return name != original.name ||
               description != original.description ||
               unitPrice != original.defaultPrice
    }

    /// Show "Save for later" when: no saved product selected (fresh custom), or modified from saved
    private var showSaveToggle: Bool {
        selectedProductId == nil || isModifiedFromSaved
    }

    private var filteredProducts: [Product] {
        if searchText.isEmpty { return products }
        let q = searchText.lowercased()
        return products.filter {
            $0.name.lowercased().contains(q) || $0.description.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $activeTab) {
                    Text("Custom").tag(0)
                    Text("Saved Items").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)

                if activeTab == 0 {
                    customItemForm
                } else {
                    savedItemsList
                }
            }
            .navigationTitle("Add Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task { await loadProducts() }
        }
    }

    // MARK: - Custom Item Form

    private var customItemForm: some View {
        ScrollView {
            VStack(spacing: 20) {
                FormSection(title: "Item Details") {
                    StyledFormField("Item Name", text: $name, placeholder: "e.g. Website Design, Logo Package")
                    StyledFormField("Description", text: $description, placeholder: "Optional details about this item")
                }

                FormSection(title: "Pricing") {
                    HStack(spacing: 12) {
                        StyledFormField("Quantity", text: $quantity, placeholder: "1", keyboard: .decimalPad)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Unit Price").appText(.caption)
                            HStack(spacing: 6) {
                                Text(currencySymbol)
                                    .foregroundStyle(Theme.Colors.textSecondary)
                                    .fontWeight(.medium)
                                TextField("0.00", text: $unitPrice)
                                    .keyboardType(.decimalPad)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Theme.Colors.background)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous).stroke(Theme.Colors.stroke, lineWidth: 1))
                        }
                    }

                    if amount > 0 {
                        HStack {
                            Text("Line Total").appText(.body, color: Theme.Colors.textSecondary)
                            Spacer()
                            Text("\(currencySymbol)\(String(format: "%.2f", amount))")
                                .appText(.headline)
                        }
                        .padding(12)
                        .background(Theme.Colors.background)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous).stroke(Theme.Colors.stroke, lineWidth: 1))
                    }
                }

                // Only show save toggle for new items or modified saved items
                if showSaveToggle {
                    Toggle(isOn: $saveAsProduct) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Save for later")
                                .appText(.detail, color: Theme.Colors.textPrimary)
                            Text(isModifiedFromSaved ? "Save as a new product" : "Add to your saved items for quick reuse")
                                .appText(.caption)
                        }
                    }
                    .tint(Theme.Colors.brand)
                    .padding(.horizontal, 4)
                }

                if !errorMessage.isEmpty {
                    InlineBanner(message: errorMessage, style: .error)
                }

                ButtonPrimary(
                    title: saveAsProduct ? "Save & Add Item" : "Add Item",
                    isLoading: isSavingProduct,
                    isDisabled: !isValid
                ) {
                    addCustomItem()
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)  // drag the form to close the keyboard
    }

    // MARK: - Saved Items List

    private var savedItemsList: some View {
        VStack(spacing: 0) {
            if products.isEmpty && !isLoadingProducts {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "archivebox")
                        .font(.system(size: 44)).foregroundStyle(Theme.Colors.textSecondary)
                    Text("No saved items").appText(.headline)
                    Text("Create a custom item and toggle \"Save for later\" to build your product library.")
                        .appText(.detail)
                        .multilineTextAlignment(.center).padding(.horizontal, 32)
                    Spacer()
                }
            } else {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.Colors.textSecondary)
                    TextField("Search saved items…", text: $searchText).autocorrectionDisabled()
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .themeCard(radius: Theme.Radius.s)
                .padding(.horizontal, 20).padding(.top, 8)

                if isLoadingProducts {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(filteredProducts) { product in
                                productRow(product)
                                if product.id != filteredProducts.last?.id {
                                    Divider().padding(.leading, 20)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func productRow(_ product: Product) -> some View {
        Button { selectProduct(product) } label: {
            HStack(spacing: 12) {
                Image(systemName: "cube.box")
                    .font(.body).foregroundStyle(Theme.Colors.brand)
                    .frame(width: 36, height: 36)
                    .background(Theme.Colors.brandSoft)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(product.name)
                        .appText(.bodyStrong)
                    if !product.description.isEmpty {
                        Text(product.description)
                            .appText(.caption).lineLimit(1)
                    }
                }
                Spacer()
                Text("\(currencySymbol)\(product.defaultPrice)")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.Colors.textPrimary)
            }
            .padding(.vertical, 14).padding(.horizontal, 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func addCustomItem() {
        if saveAsProduct {
            isSavingProduct = true
            Task {
                _ = try? await APIClient.shared.request(
                    Product.self, method: "POST", path: "/invoices/products/",
                    body: ["name": name, "description": description, "default_price": unitPrice]
                )
                await MainActor.run { isSavingProduct = false }
            }
        }
        onAdd(LocalItem(name: name, description: description, quantity: Double(quantity) ?? 1, unitPrice: Double(unitPrice) ?? 0))
        dismiss()
    }

    private func selectProduct(_ product: Product) {
        name = product.name
        description = product.description
        unitPrice = product.defaultPrice
        quantity = "1"
        selectedProductId = product.publicId
        saveAsProduct = false
        activeTab = 0
    }

    private func loadProducts() async {
        do {
            let fetched = try await APIClient.shared.request([Product].self, method: "GET", path: "/invoices/products/")
            await MainActor.run { products = fetched; isLoadingProducts = false }
        } catch {
            await MainActor.run { isLoadingProducts = false }
        }
    }
}
