// Screens/Invoices/CreateInvoiceScreen.swift
// Full-screen modal for creating, editing, and duplicating invoices.
//
// Three modes:
//   1. Create:    CreateInvoiceScreen(isPresented: $show)
//   2. Edit:      CreateInvoiceScreen(isPresented: $show, editInvoice: invoice)
//   3. Duplicate: CreateInvoiceScreen(isPresented: $show, duplicateFrom: invoice)

import SwiftUI
import RevenueCatUI

struct LocalItem: Identifiable {
    let id = UUID()
    var name: String
    var description: String
    var quantity: Double
    var unitPrice: Double
    var amount: Double { quantity * unitPrice }
}

let maxInvoiceItems = 7

struct CreateInvoiceScreen: View {
    @Binding var isPresented: Bool

    var editInvoice: Invoice? = nil
    var duplicateFrom: Invoice? = nil

    private var mode: FormMode {
        if editInvoice != nil { return .edit }
        if duplicateFrom != nil { return .duplicate }
        return .create
    }

    private var sourceInvoice: Invoice? { editInvoice ?? duplicateFrom }

    struct LimitHit: Identifiable {
        let id = UUID()
        let usage: UsageInfo
        var apiMessage: String? = nil
    }

    /// New invoices only (create and duplicate); editing doesn't count against the limit.
    private var limitBlocksForm: Bool { mode != .edit && auth.usage?.isAtLimit == true }

    private enum FormMode {
        case create, edit, duplicate
        var title: String {
            switch self {
            case .create:    return "New Invoice"
            case .edit:      return "Edit Invoice"
            case .duplicate: return "Duplicate Invoice"
            }
        }
        var saveButtonTitle: String {
            switch self {
            case .create:    return "Preview & Save"
            case .edit:      return "Save Changes"
            case .duplicate: return "Preview & Save"
            }
        }
    }

    // MARK: - Form State

    @State private var selectedClient: Client? = nil
    @State private var issueDate = Date()
    @State private var dueDate = Date().addingTimeInterval(30 * 24 * 60 * 60)
    @State private var paymentTerms = ""
    /// Number fields near the bottom of the form; scrolled into view when focused.
    private enum AmountField: Hashable { case tax, discount }
    @FocusState private var focusedAmountField: AmountField?
    @State private var currency = "USD"
    @State private var language = "en"
    @State private var templateSlug = "classic"
    @State private var items: [LocalItem] = []
    @State private var taxRate = ""
    @State private var taxInclusive = false
    @State private var discountType = "none"
    @State private var discountValue = ""
    @State private var notes = ""
    @State private var paymentUrl = ""

    /// Form state right after loading, to tell whether Cancel would throw away changes.
    @State private var initialSnapshot: String?
    @State private var showDiscardConfirm = false

    // Business profile
    @State private var businessProfiles: [BusinessProfile] = []
    @State private var selectedProfileId: String = ""

    @State private var currencies: [Currency] = []
    @State private var languages: [Language] = []
    @State private var clients: [Client] = []

    @State private var showClientPicker = false
    @State private var showAddItem = false
    @State private var showTemplatePicker = false
    @State private var templates: [InvoiceTemplate] = []
    
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage = ""
    @State private var savedInvoiceId: String? = nil
    @State private var showPreview = false
    /// The invoice limit was hit: shows InvoiceLimitSheet on top of the form (the form stays filled in).
    @State private var limitHit: LimitHit? = nil
    var auth = AuthManager.shared
    @State private var needsBusinessProfile = false
    @State private var showBusinessProfile = false

    // MARK: - Computed

    private var subtotal: Double { items.reduce(0) { $0 + $1.amount } }
    private var discountAmount: Double {
        let val = Money.parse(discountValue) ?? 0   // accepts "10,5" and "10.5"
        switch discountType {
        case "percent": return subtotal * (val / 100)
        case "fixed":   return min(val, subtotal)
        default:        return 0
        }
    }
    private var taxableAmount: Double { subtotal - discountAmount }
    private var taxAmount: Double {
        let rate = Money.parse(taxRate) ?? 0
        if taxInclusive { return taxableAmount - (taxableAmount / (1 + rate / 100)) }
        return taxableAmount * (rate / 100)
    }
    private var total: Double {
        if taxInclusive { return taxableAmount }
        return taxableAmount + taxAmount
    }
    private var currencySymbol: String { Money.symbol(for: currency) }
    private var isFormValid: Bool { selectedClient != nil && !items.isEmpty }
    private var selectedProfile: BusinessProfile? {
        businessProfiles.first(where: { $0.publicId == selectedProfileId })
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                if isLoading {
                    ProgressView("Loading…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if needsBusinessProfile {
                    VStack(spacing: 20) {
                        Spacer()
                        Image(systemName: "building.2")
                            .font(.system(size: 48)).foregroundStyle(Theme.Colors.textSecondary)
                        Text("Set up your business first")
                            .appText(.headline)
                        Text("Add your company name, address, and payment details so they appear on your invoices.")
                            .appText(.detail)
                            .multilineTextAlignment(.center).padding(.horizontal, 32)
                        Button("Set Up Business Profile") {
                            showBusinessProfile = true
                        }
                        .buttonStyle(.primary)
                        .padding(.horizontal, 40)
                        Spacer()
                    }
                } else {
                    ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 24) {
                            // Say it before anyone fills in the form for nothing.
                            if limitBlocksForm, let usage = auth.usage {
                                limitBanner(usage)
                            }

                            if mode == .edit, let inv = editInvoice {
                                modeIndicator(icon: "pencil.circle", text: "Editing \(inv.invoiceNumber)", color: Theme.Colors.brand)
                            } else if mode == .duplicate, let inv = duplicateFrom {
                                modeIndicator(icon: "doc.on.doc", text: "Duplicating from \(inv.invoiceNumber)", color: .purple)
                            }

                            // Business profile picker (only when multiple profiles exist)
                            if businessProfiles.count > 1 {
                                businessProfileSection
                            }

                            clientSection
                            detailsSection
                            itemsSection
                            taxDiscountSection
                            totalsSection
                            notesSection
                        }
                        .padding(.horizontal, horizontalPadding)
                        .padding(.top, 16)
                        .padding(.bottom, 100)
                    }
                    .formKeyboard()  // Theme.swift: close on scroll + Done key
                    // The system scroll stops short for these fields (they end up behind the
                    // keyboard's Done bar), so center the focused one once the keyboard is up.
                    .onChange(of: focusedAmountField) { _, field in
                        guard let field else { return }
                        Task {
                            try? await Task.sleep(for: .milliseconds(350))
                            withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(field, anchor: .center) }
                        }
                    }
                    }

                    VStack {
                        Spacer()
                        VStack(spacing: 8) {
                            if !errorMessage.isEmpty {
                                InlineBanner(message: errorMessage, style: .error)
                                    .padding(.horizontal, horizontalPadding)
                            }
                            ButtonPrimary(
                                title: mode.saveButtonTitle,
                                isLoading: isSaving,
                                isDisabled: !isFormValid
                            ) { primaryAction() }
                            .padding(.horizontal, horizontalPadding)
                            .padding(.bottom, 8)
                        }
                        .padding(.top, 20)
                        // U5: soft fade into the page instead of a grey band.
                        .background(
                            LinearGradient(
                                stops: [.init(color: Theme.Colors.background.opacity(0), location: 0),
                                        .init(color: Theme.Colors.background, location: 0.35)],
                                startPoint: .top, endPoint: .bottom
                            )
                            .ignoresSafeArea(.all, edges: .bottom)
                        )
                    }
                    // F-08: the bar stays at the bottom while typing (behind the keyboard)
                    // instead of riding up and covering the field you're editing.
                    .ignoresSafeArea(.keyboard, edges: .bottom)
                }
            }
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if hasUnsavedChanges { showDiscardConfirm = true } else { isPresented = false }
                    }
                }
            }
            // An alert (not a confirmationDialog): on iOS 26 a dialog from a toolbar button becomes a
            // popover without the "Keep editing" option.
            .alert("Discard this invoice?", isPresented: $showDiscardConfirm) {
                Button("Discard changes", role: .destructive) { isPresented = false }
                Button("Keep editing", role: .cancel) {}
            } message: {
                Text("Your changes haven't been saved.")
            }
            .task {
                await loadFormData()
                if mode != .edit { await auth.refreshMe() }   // fresh numbers for the limit banner
            }
            .sheet(isPresented: $showClientPicker) {
                ClientPickerSheet(clients: $clients, selected: $selectedClient)
            }
            .sheet(isPresented: $showAddItem) {
                AddItemSheet(currency: currency) { newItem in items.append(newItem) }
            }
            .sheet(isPresented: $showTemplatePicker) {
                TemplatePickerSheet(templates: templates, selected: $templateSlug)
            }
            .navigationDestination(isPresented: $showPreview) {
                if let invoiceId = savedInvoiceId {
                    InvoiceDetailScreen(invoiceId: invoiceId)
                }
            }
            .onChange(of: showPreview) { oldValue, newValue in
                // When user taps back from preview, close the entire create screen
                if oldValue == true && newValue == false && savedInvoiceId != nil {
                    isPresented = false
                }
            }
            .sheet(item: $limitHit) { hit in
                InvoiceLimitSheet(usage: hit.usage, apiMessage: hit.apiMessage)
            }
            .fullScreenCover(isPresented: $showBusinessProfile, onDismiss: {
                Task { await loadFormData() }
            }) {
                NavigationStack { BusinessProfileScreen() }
            }
        }
    }

    // MARK: - Limit Banner

    private func limitBanner(_ usage: UsageInfo) -> some View {
        Button { limitHit = LimitHit(usage: usage) } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(Theme.Colors.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text(usage.limitTitle).appText(.bodyStrong)
                    Text(usage.limitKind == .lifetime ? "Pick a plan to save this invoice." : usage.limitMessage())
                        .appText(.detail)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.Colors.textTertiary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.warning.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// A refusal from the API. The invoice limit (with usage) opens the limit sheet; item and
    /// template refusals use the same code without usage and stay a plain message.
    private func handleSaveError(_ error: Error) {
        isSaving = false
        if case .limitReached(let msg, let usage) = error as? APIError {
            if let usage {
                limitHit = LimitHit(usage: usage, apiMessage: msg)
                Task { await auth.refreshMe() }   // Home and the banner show the same numbers
            } else {
                errorMessage = msg
            }
            return
        }
        errorMessage = (error as? APIError)?.errorDescription ?? error.localizedDescription
    }

    // MARK: - Mode Indicator

    private func modeIndicator(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(color)
            Text(text).appText(.detail)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.s, style: .continuous))
    }

    // MARK: - Business Profile Picker

    private var businessProfileSection: some View {
        FormSection(title: "Business Profile") {
            FormPicker(
                label: "Send From",
                displayText: selectedProfile?.displayName ?? "Select profile",
                items: businessProfiles,
                itemLabel: { profile in
                    let suffix = profile.isDefault ? " (Default)" : ""
                    return (profile.displayName) + suffix
                },
                isSelected: { $0.publicId == selectedProfileId },
                onSelect: { profile in
                    selectedProfileId = profile.publicId
                    applyProfileDefaults(profile)
                }
            )
        }
    }

    /// When user switches business profile, update the form defaults
    private func applyProfileDefaults(_ profile: BusinessProfile) {
        // Only update defaults if in create/duplicate mode and fields haven't been manually changed
        if mode != .edit {
            templateSlug = profile.defaultTemplate
            currency = profile.defaultCurrency
            language = profile.defaultLanguage
            if (Money.parse(taxRate) ?? 0) == 0 {
                taxRate = Money.inputString(profile.defaultTaxRate)   // "21", not "21.00"
            }
            if paymentTerms.isEmpty {
                paymentTerms = profile.defaultPaymentTerms
            }
            dueDate = Calendar.current.date(
                byAdding: .day, value: profile.defaultDueDays, to: issueDate
            ) ?? dueDate
        }
    }

    // MARK: - Client Section

    private var clientSection: some View {
        FormSection(title: "Bill To") {
            Button { showClientPicker = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "person.circle.fill").font(.title3).foregroundStyle(Theme.Colors.textSecondary)
                    if let client = selectedClient {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(client.displayName).appText(.body)
                            if !client.email.isEmpty { Text(client.email).appText(.caption) }
                        }
                    } else {
                        Text("Select Client").appText(.body, color: Theme.Colors.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.Colors.textTertiary)
                }
                .themeInput()   // Theme.Input
                .contentShape(Rectangle())
            }
        }
    }

    // MARK: - Details

    private var detailsSection: some View {
        FormSection(title: "Details") {
            FormTappableRow(label: "Template",
                displayText: templates.first(where: { $0.slug == templateSlug })?.name ?? templateSlug
            ) { showTemplatePicker = true }
            DatePicker("Issue Date", selection: $issueDate, displayedComponents: .date)
            DatePicker("Due Date", selection: $dueDate, displayedComponents: .date)
            FormPicker(
                label: "Currency",
                displayText: currencies.first(where: { $0.code == currency }).map { "\($0.symbol)  \($0.code) — \($0.name)" } ?? "Select",
                items: currencies, itemLabel: { "\($0.symbol)  \($0.code) — \($0.name)" },
                isSelected: { $0.code == currency }, onSelect: { currency = $0.code }
            )
            FormPicker(
                label: "Language",
                displayText: languages.first(where: { $0.code == language })?.name ?? "Select",
                items: languages, itemLabel: { $0.name },
                isSelected: { $0.code == language }, onSelect: { language = $0.code }
            )
            StyledFormField("Payment Terms", text: $paymentTerms, placeholder: "e.g. Net 30, Due on Receipt", maxLines: 2)
        }
    }

    // MARK: - Items

    private var itemsSection: some View {
        FormSection(title: "Items") {
            if items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "cart").font(.title2).foregroundStyle(Theme.Colors.textSecondary)
                    Text("No items yet").appText(.detail)
                }.frame(maxWidth: .infinity).padding(.vertical, 16)
            } else {
                ForEach(items) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).appText(.body).lineLimit(1)
                            if !item.description.isEmpty {
                                Text(item.description).appText(.caption).lineLimit(1)
                            }
                            Text("\(formatQty(item.quantity)) × \(Money.format(item.unitPrice, currency: currency))")
                                .appText(.caption)
                        }
                        Spacer()
                        Text(Money.format(item.amount, currency: currency)).appText(.bodyStrong)
                        Button { items.removeAll { $0.id == item.id } } label: {
                            Image(systemName: "trash").font(.caption).foregroundStyle(Theme.Colors.danger)
                        }
                    }
                    .themeInput()   // Theme.Input
                }
            }
            if items.count < maxInvoiceItems {
                Button { showAddItem = true } label: {
                    HStack(spacing: 6) { Image(systemName: "plus.circle.fill"); Text("Add Item").fontWeight(.medium) }
                        .font(.subheadline).foregroundStyle(Theme.Colors.brand).frame(maxWidth: .infinity).padding(.vertical, 10)
                }
            } else {
                Text("Maximum \(maxInvoiceItems) items reached")
                    .appText(.caption).frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Tax & Discount

    private var taxDiscountSection: some View {
        FormSection(title: "Tax & Discount") {
            HStack {
                Text("Tax Rate").appText(.detail, color: Theme.Colors.textPrimary); Spacer()
                TextField("0", text: $taxRate)
                    .focused($focusedAmountField, equals: .tax)
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 60)
                    .themeInput(focused: focusedAmountField == .tax, compact: true)
                Text("%").foregroundStyle(Theme.Colors.textSecondary)
            }
            .id(AmountField.tax)
            Toggle("Tax Inclusive", isOn: $taxInclusive)
            VStack(alignment: .leading, spacing: 6) {
                Text("Discount").appText(.caption)
                Picker("", selection: $discountType) {
                    Text("None").tag("none"); Text("Percentage").tag("percent"); Text("Fixed").tag("fixed")
                }.pickerStyle(.segmented)
            }
            if discountType != "none" {
                HStack {
                    TextField("0", text: $discountValue).keyboardType(.decimalPad)
                        .focused($focusedAmountField, equals: .discount)
                        .themeInput(focused: focusedAmountField == .discount)
                    Text(discountType == "percent" ? "%" : currencySymbol).foregroundStyle(Theme.Colors.textSecondary).fontWeight(.medium)
                }
                .id(AmountField.discount)
            }
        }
    }

    // MARK: - Totals

    private var totalsSection: some View {
        VStack(spacing: 8) {
            totalRow("Subtotal", value: subtotal)
            if discountAmount > 0 { totalRow("Discount", value: -discountAmount, color: Theme.Colors.success) }
            if (Money.parse(taxRate) ?? 0) > 0 { totalRow("Tax (\(taxRate)%)", value: taxAmount) }
            Divider()
            HStack {
                Text("Total").appText(.headline); Spacer()
                Text(Money.format(total, currency: currency)).appText(.headline)
            }
        }
        .padding(16)
        // Outline, not a filled card: a fill like the inputs' made the totals look editable.
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.m, style: .continuous)
            .stroke(Theme.Colors.stroke, lineWidth: 1))
    }

    private func totalRow(_ label: String, value: Double, color: Color = Theme.Colors.textPrimary) -> some View {
        HStack {
            Text(label).appText(.detail); Spacer()
            Text(Money.format(value, currency: currency)).appText(.detail, color: color)
        }
    }

    // MARK: - Notes

    private var notesSection: some View {
        FormSection(title: "Notes") {
            FormTextEditor(label: "", text: $notes, placeholder: "Payment instructions, thank you message…", minHeight: 80)
            StyledFormField("Payment Link (optional)", text: $paymentUrl, placeholder: "https://", keyboard: .URL, autocap: .never)
        }
    }

    // MARK: - Helpers

    /// "2" or "1,5" (NL) / "1.5" (EN).
    private func formatQty(_ value: Double) -> String { Money.inputString(value) }
    private var dateFormatter: DateFormatter { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }
    private var horizontalPadding: CGFloat {
        let w = UIScreen.main.bounds.width; if w > 430 { return 24 }; if w > 390 { return 20 }; return 16
    }

    // MARK: - Load Form Data

    // MARK: - Unsaved Changes

    /// Everything the user can edit, as one comparable value.
    private var formSnapshot: String {
        let itemsPart = items.map { "\($0.name)|\($0.description)|\($0.quantity)|\($0.unitPrice)" }.joined(separator: ";")
        return [
            selectedClient?.publicId ?? "", selectedProfileId,
            "\(issueDate.timeIntervalSince1970.rounded())", "\(dueDate.timeIntervalSince1970.rounded())",
            paymentTerms, currency, language, templateSlug, itemsPart,
            taxRate, "\(taxInclusive)", discountType, discountValue, notes, paymentUrl,
        ].joined(separator: "\u{1F}")
    }

    /// True when the form was edited and not saved yet.
    private var hasUnsavedChanges: Bool {
        guard savedInvoiceId == nil, let initialSnapshot else { return false }
        return formSnapshot != initialSnapshot
    }

    private func loadFormData() async {
        do {
            async let cReq = APIClient.shared.request([Currency].self, method: "GET", path: "/invoices/currencies/")
            async let lReq = APIClient.shared.request([Language].self, method: "GET", path: "/invoices/languages/")
            async let clReq = APIClient.shared.request([Client].self, method: "GET", path: "/accounts/clients/")
            async let pReq = APIClient.shared.request([BusinessProfile].self, method: "GET", path: "/accounts/business-profiles/")
            async let tmplReq = APIClient.shared.request([InvoiceTemplate].self, method: "GET", path: "/invoices/templates/")
            let (c, l, cl, p) = try await (cReq, lReq, clReq, pReq)
            let t = try await tmplReq

            await MainActor.run {
                currencies = c; languages = l; clients = cl; businessProfiles = p; templates = t

                if let source = sourceInvoice {
                    prefillFromInvoice(source)
                    if let clientId = source.clientSnapshot["public_id"]?.stringValue {
                        selectedClient = clients.first { $0.publicId == clientId }
                    } else {
                        let name = source.clientName
                        selectedClient = clients.first { $0.displayName == name }
                    }
                    // For edit/duplicate, try to match the profile used
                    // Default to the default profile
                    if let defaultProfile = p.first(where: { $0.isDefault }) ?? p.first {
                        selectedProfileId = defaultProfile.publicId
                    }
                    needsBusinessProfile = false
                } else if let defaultProfile = p.first(where: { $0.isDefault }) ?? p.first,
                          !defaultProfile.companyName.isEmpty {
                    // Create mode: select default profile and apply its defaults
                    selectedProfileId = defaultProfile.publicId
                    applyProfileDefaults(defaultProfile)
                    needsBusinessProfile = false
                } else {
                    needsBusinessProfile = true
                }

                isLoading = false
                initialSnapshot = formSnapshot
                Analytics.shared.track(.invoiceStarted)
            }
        } catch {
            await MainActor.run {
                errorMessage = (error as? APIError)?.errorDescription ?? "Failed to load"
                isLoading = false
            }
        }
    }

    private func prefillFromInvoice(_ inv: Invoice) {
        currency = inv.currency; language = inv.language
        templateSlug = inv.templateSlug; paymentTerms = inv.paymentTerms
        notes = inv.notes; paymentUrl = inv.paymentUrl ?? ""; taxRate = Money.inputString(inv.taxRate); taxInclusive = inv.taxInclusive
        discountType = inv.discountType; discountValue = Money.inputString(inv.discountValue)

        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        if mode == .edit {
            issueDate = df.date(from: inv.issueDate) ?? Date()
            dueDate = df.date(from: inv.dueDate) ?? Date()
        } else {
            issueDate = Date()
            if let originalIssue = df.date(from: inv.issueDate),
               let originalDue = df.date(from: inv.dueDate) {
                let daysBetween = Calendar.current.dateComponents([.day], from: originalIssue, to: originalDue).day ?? 30
                dueDate = Calendar.current.date(byAdding: .day, value: daysBetween, to: issueDate) ?? Date()
            }
        }

        items = inv.items.map { item in
            LocalItem(name: item.name, description: item.description,
                      quantity: Double(item.quantity) ?? 1, unitPrice: Double(item.unitPrice) ?? 0)
        }

        if mode == .edit { savedInvoiceId = inv.publicId }
    }

    // MARK: - Build API Body

    private func buildBody() -> [String: Any] {
        var body: [String: Any] = [
            "template_slug": templateSlug, "language": language, "currency": currency,
            "issue_date": dateFormatter.string(from: issueDate),
            "due_date": dateFormatter.string(from: dueDate),
            "payment_terms": paymentTerms, "notes": notes, "payment_url": paymentUrl,
            // Typed values may use a comma ("21,5"); the API always gets "21.50".
            "tax_rate": Money.apiString(taxRate),
            "tax_inclusive": taxInclusive,
            "discount_type": discountType,
            "discount_value": Money.apiString(discountValue),
            "items": items.enumerated().map { i, item in
                ["name": item.name, "description": item.description,
                 "quantity": Money.apiString(item.quantity), "unit_price": Money.apiString(item.unitPrice),
                 "sort_order": i] as [String: Any]
            }
        ]
        if let client = selectedClient { body["client_id"] = client.publicId }
        // Send selected business profile so the API uses that sender
        if !selectedProfileId.isEmpty { body["business_profile_id"] = selectedProfileId }
        return body
    }

    // MARK: - Save Logic

    private func primaryAction() {
        switch mode {
        case .edit:      saveEdit()
        case .create:    saveAndPreview()
        case .duplicate: saveAndPreview()
        }
    }

    private func saveEdit() {
        guard let invoiceId = editInvoice?.publicId else { return }
        isSaving = true; errorMessage = ""
        Task {
            do {
                _ = try await APIClient.shared.request(
                    Invoice.self, method: "PUT", path: "/invoices/\(invoiceId)/", body: buildBody())
                await MainActor.run {
                    isSaving = false; isPresented = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = (error as? APIError)?.errorDescription ?? "Failed to save"; isSaving = false
                }
            }
        }
    }

    private func saveAndPreview() {
        if savedInvoiceId != nil { showPreview = true; return }
        isSaving = true; errorMessage = ""
        Task {
            do {
                let result = try await APIClient.shared.request(
                    Invoice.self, method: "POST", path: "/invoices/", body: buildBody())
                await MainActor.run {
                    savedInvoiceId = result.publicId;
                    isSaving = false;
                    showPreview = true
                }
                // U25/I31: the notification prompt now comes after the first successful share
                // (InvoiceDetailScreen), not on top of the preview.
            } catch {
                await MainActor.run { handleSaveError(error) }
            }
        }
    }

    private func saveDraft() {
        guard savedInvoiceId == nil else { isPresented = false; return }
        isSaving = true; errorMessage = ""
        Task {
            do {
                _ = try await APIClient.shared.request(
                    Invoice.self, method: "POST", path: "/invoices/", body: buildBody())
                await MainActor.run { isSaving = false; isPresented = false }
            } catch {
                await MainActor.run { handleSaveError(error) }
            }
        }
    }
}
