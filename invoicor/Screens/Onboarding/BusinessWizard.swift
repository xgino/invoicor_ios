// =================================================================
// FILE: Screens/Onboarding/BusinessWizard.swift
// =================================================================

import SwiftUI

struct BusinessWizard: View {
    @State private var step = 0
    @State private var bgPhase: CGFloat = 0
    @State private var showSuccess = false

    // Step 1
    @State private var companyName = ""
    @State private var fullName = ""

    // Step 2
    @State private var addressLine1 = ""
    @State private var city = ""
    @State private var postalCode = ""
    @State private var country = ""
    @State private var email = ""

    // Step 3
    @State private var currency = "USD"
    @State private var taxRate = ""
    @State private var paymentTerms = ""

    @State private var isSaving = false
    @State private var errorMessage = ""

    private let totalSteps = 3

    var body: some View {
        NavigationStack {
        ZStack {
            // Ambient background: soft brand tints on the page background
            ZStack {
                Theme.Colors.background

                Circle()
                    .fill(RadialGradient(
                        colors: [Theme.Colors.brand.opacity(0.08), .clear],
                        center: .center, startRadius: 20, endRadius: 200
                    ))
                    .frame(width: 400, height: 400)
                    .offset(x: -100 + sin(bgPhase * 0.6) * 30, y: -250 + cos(bgPhase * 0.4) * 20)

                Circle()
                    .fill(RadialGradient(
                        colors: [Theme.Colors.brand.opacity(0.05), .clear],
                        center: .center, startRadius: 10, endRadius: 180
                    ))
                    .frame(width: 360, height: 360)
                    .offset(x: 120 + cos(bgPhase * 0.5) * 25, y: 300 + sin(bgPhase * 0.7) * 15)
            }
            .ignoresSafeArea()
            // Allow user to tap anywhere on the background to hide the keyboard
            .onTapGesture {
                hideKeyboard()
            }

            if showSuccess {
                // Success animation before transitioning to main app
                VStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .fill(Theme.Colors.success.opacity(0.1))
                            .frame(width: 100, height: 100)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(Theme.Colors.success)
                    }
                    Text("You're all set!")
                        .appText(.title)
                    Text("Let's create your first invoice")
                        .appText(.detail)
                }
                .transition(.scale.combined(with: .opacity))
            } else {
                VStack(spacing: 0) {
                    // Progress (solid background so scrolling content slides cleanly underneath)
                    HStack(spacing: 0) {
                        HStack(spacing: 8) {
                            ForEach(0..<totalSteps, id: \.self) { i in
                                Capsule()
                                    .fill(i <= step ? Theme.Colors.brand : Theme.Colors.stroke)
                                    .frame(width: i == step ? 28 : 8, height: 8)
                                    .animation(.spring(response: 0.4), value: step)
                            }
                        }
                        Spacer()
                        Text("\(step + 1) of \(totalSteps)")
                            .appText(.caption)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                    .background(Theme.Colors.background)
                    .zIndex(1)

                    TabView(selection: $step) {
                        WizardStepOne(
                            companyName: $companyName,
                            fullName: $fullName,
                            onNext: {
                                hideKeyboard() // Dismiss keyboard when continuing
                                withAnimation(.easeInOut(duration: 0.35)) { step = 1 }
                            }
                        ).tag(0)

                        WizardStepTwo(
                            addressLine1: $addressLine1,
                            city: $city,
                            postalCode: $postalCode,
                            country: $country,
                            email: $email,
                            onNext: {
                                hideKeyboard() // Dismiss keyboard when continuing
                                withAnimation(.easeInOut(duration: 0.35)) { step = 2 }
                            }
                        ).tag(1)

                        WizardStepThree(
                            currency: $currency,
                            taxRate: $taxRate,
                            paymentTerms: $paymentTerms,
                            isSaving: $isSaving,
                            errorMessage: $errorMessage,
                            onSave: {
                                hideKeyboard() // Dismiss keyboard before saving
                                await saveAndFinish()
                            }
                        ).tag(2)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .animation(.easeInOut(duration: 0.35), value: step)
                    .clipped()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)  // NavigationStack only hosts the keyboard "Done" toolbar
        }
        .onAppear {
            currency = Locale.current.currency?.identifier ?? "USD"
            // U15/I33: tax and terms from the region (NL: 21%, 14 days), never 0% by default for NL.
            if taxRate.isEmpty { taxRate = RegionDefaults.taxRate }
            if paymentTerms.isEmpty { paymentTerms = RegionDefaults.paymentTerms }
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                bgPhase = .pi * 2
            }
        }
    }

    // MARK: - Save

    private func saveAndFinish() async {
        isSaving = true
        errorMessage = ""

        let name = companyName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            errorMessage = "Company name is required"
            isSaving = false
            return
        }

        // Map payment terms to due days and display text
        let dueDays: Int
        switch paymentTerms {
        case "Net 15":         dueDays = 15
        case "Net 30":         dueDays = 30
        case "Net 60":         dueDays = 60
        case "Due on Receipt": dueDays = 0
        case "14 Days":        dueDays = 14
        default:               dueDays = 30
        }
        // Printed on every invoice, so write it in the invoice language (a Dutch invoice
        // showed "Please remit payment within 14 days").
        let invoiceLanguage = RegionDefaults.invoiceLanguage
        let termsText = RegionDefaults.paymentTermsText(days: dueDays, language: invoiceLanguage)

        var body: [String: Any] = [
            "company_name": name,
            "default_currency": currency,
            "default_language": invoiceLanguage,   // #20: was never sent, so always "en"
            "default_tax_rate": Money.apiString(taxRate),   // custom rate may be typed as "21,5"
            "default_payment_terms": termsText,
            "default_due_days": dueDays,
        ]
        // The template the onboarding showed ("Your plumber invoice is ready") becomes the
        // business's default, so the first invoice really uses it.
        if let template = OnboardingManager.shared.chosenTemplateId, !template.isEmpty {
            body["default_template"] = template
        }
        if !addressLine1.isEmpty { body["address_line_1"] = addressLine1 }
        if !city.isEmpty { body["city"] = city }
        if !postalCode.isEmpty { body["postal_code"] = postalCode }
        if !country.isEmpty { body["country"] = country }
        if !email.isEmpty { body["email"] = email }

        do {
            let profiles = try await APIClient.shared.request(
                [BusinessProfile].self, method: "GET", path: "/accounts/business-profiles/"
            )
            if profiles.contains(where: { !$0.companyName.trimmingCharacters(in: .whitespaces).isEmpty }) {
                // Never save over a business that's already set up (name, currency, tax, terms,
                // template). If we got here anyway, just open the app with what's there.
            } else if let existing = profiles.first {
                _ = try await APIClient.shared.request(
                    BusinessProfile.self, method: "PUT",
                    path: "/accounts/business-profiles/\(existing.publicId)/", body: body
                )
            } else {
                _ = try await APIClient.shared.request(
                    BusinessProfile.self, method: "POST",
                    path: "/accounts/business-profiles/", body: body
                )
            }

            // Show success animation
            await MainActor.run {
                isSaving = false
                withAnimation(.spring(response: 0.5)) { showSuccess = true }
            }

            // Wait for animation, then complete
            try? await Task.sleep(nanoseconds: 1_500_000_000)

            // REPLACE THE OLD COMPLETION LOGIC WITH THIS:
            await AuthManager.shared.refreshMe()
            
            await MainActor.run {
                // "Let's create your first invoice" → open Create directly (I24)
                AuthManager.shared.pendingFirstInvoice = true
                // This triggers RootView to transition to MainTabView
                AuthManager.shared.hasBusinessProfile = true
            }

        } catch {
            await MainActor.run {
                errorMessage = (error as? APIError)?.errorDescription ?? "Failed to save"
                isSaving = false
            }
        }
    }
}

// MARK: - Region Defaults

/// Starting values for the wizard, from the phone's region. The user can change them.
/// Standard VAT rates; Gin verifies per country before relying on them.
enum RegionDefaults {
    private static var region: String { Locale.current.region?.identifier ?? "" }

    private static let vatRates: [String: String] = [
        "NL": "21", "BE": "21", "DE": "19", "FR": "20", "ES": "21", "IT": "22",
        "AT": "20", "IE": "23", "PT": "23", "LU": "17", "GB": "20",
    ]

    /// Default tax rate as entered in the form ("21"), or "0" when the region is unknown.
    static var taxRate: String { vatRates[region] ?? "0" }

    /// Payment terms key used by the wizard: 14 days in NL/BE, otherwise 30.
    static var paymentTerms: String { ["NL", "BE"].contains(region) ? "14 Days" : "Net 30" }

    /// Default payment terms line, in the invoice language. Unlisted languages use English.
    static func paymentTermsText(days: Int, language: String) -> String {
        switch language {
        case "nl": return days == 0 ? "Betaling bij ontvangst van deze factuur"
                                    : "Graag betalen binnen \(days) dagen na factuurdatum"
        case "de": return days == 0 ? "Zahlbar sofort nach Erhalt der Rechnung"
                                    : "Zahlbar innerhalb von \(days) Tagen nach Rechnungsdatum"
        case "fr": return days == 0 ? "Paiement à réception de la facture"
                                    : "Paiement sous \(days) jours à compter de la date de facture"
        case "es": return days == 0 ? "Pago a la recepción de esta factura"
                                    : "Pago en un plazo de \(days) días desde la fecha de factura"
        default:   return days == 0 ? "Payment due upon receipt of this invoice"
                                    : "Payment due within \(days) days of invoice date"
        }
    }

    /// Invoice languages the API can render (utils/translations.py in invoicor_api).
    private static let supportedLanguages: Set<String> = ["en", "nl", "de", "fr", "es", "pt", "it", "pl", "sv", "da", "nb"]

    /// The usual business language per region.
    private static let regionLanguages: [String: String] = [
        "NL": "nl", "DE": "de", "AT": "de", "FR": "fr", "LU": "fr", "ES": "es", "PT": "pt", "BR": "pt",
        "IT": "it", "PL": "pl", "SE": "sv", "DK": "da", "NO": "nb",
        "GB": "en", "IE": "en", "US": "en", "CA": "en", "AU": "en", "NZ": "en",
        "MX": "es", "AR": "es", "CO": "es", "CL": "es",
    ]

    /// Default invoice language (#20, U21/I33): a Dutch business gets Dutch invoices.
    /// Multilingual regions (BE, CH) and unknown regions use the phone's language when the API
    /// supports it; everything else falls back to English. Changeable in Business Profile.
    static var invoiceLanguage: String {
        let phoneLanguage = Locale.current.language.languageCode?.identifier ?? "en"
        switch region {
        case "BE": return ["nl", "fr", "de"].contains(phoneLanguage) ? phoneLanguage : "nl"
        case "CH": return ["de", "fr", "it"].contains(phoneLanguage) ? phoneLanguage : "de"
        default:
            if let language = regionLanguages[region] { return language }
            return supportedLanguages.contains(phoneLanguage) ? phoneLanguage : "en"
        }
    }
}

// MARK: - Brand Colors

/// Fields of the wizard, used for focus and Return-key chaining.
private enum WizardField: Hashable {
    case company, name, street, city, postal, country, email, customTax
}

private extension View {
    /// ONE shared selected/unselected look for chips and option rows.
    func wizardOption(selected: Bool, radius: CGFloat) -> some View {
        self
            .background(selected ? Theme.Colors.brandSoft : Theme.Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(selected ? Theme.Colors.brand : Theme.Colors.stroke,
                            lineWidth: selected ? 1.5 : 1)
            )
    }
}

/// Brand-tinted circle icon header shared by the three steps.
private struct WizardIcon: View {
    let systemName: String
    let size: CGFloat
    let iconFloat: Bool
    let appeared: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.Colors.brand.opacity(0.15), lineWidth: 1.5)
                .frame(width: 90, height: 90)
                .scaleEffect(iconFloat ? 1.08 : 0.95)
            Circle()
                .fill(Theme.Colors.brandSoft)
                .frame(width: 76, height: 76)
            Image(systemName: systemName)
                .font(.system(size: size))
                .foregroundStyle(Theme.Colors.brand)
        }
        .offset(y: iconFloat ? -4 : 4)
        .padding(.bottom, 24)
        .opacity(appeared ? 1 : 0)
        .scaleEffect(appeared ? 1 : 0.7)
    }
}

// MARK: - Step 1: Your Business

private struct WizardStepOne: View {
    @Binding var companyName: String
    @Binding var fullName: String
    let onNext: () -> Void
    @State private var appeared = false
    @State private var iconFloat = false
    @FocusState private var focus: WizardField?

    private var canContinue: Bool {
        !companyName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Spacer(minLength: 40)

                WizardIcon(systemName: "building.2.fill", size: 30, iconFloat: iconFloat, appeared: appeared)

                Text("Your business name")
                    .appText(.title)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)  // U17: wrap instead of cutting off
                    .padding(.horizontal, 32)
                    .padding(.bottom, 6)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 15)

                Text("This appears at the top of every invoice")
                    .appText(.detail)
                    .padding(.bottom, 40)
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 16) {
                    WizardInput(
                        icon: "briefcase", field: .company, focus: $focus,
                        label: "Company or Business Name",
                        text: $companyName, placeholder: "e.g. Studio Nova",
                        submitLabel: .next,
                        onSubmit: { focus = .name }
                    )
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                    .animation(.spring(response: 0.6).delay(0.15), value: appeared)

                    WizardInput(
                        icon: "person", field: .name, focus: $focus,
                        label: "Your Name",
                        text: $fullName, placeholder: "e.g. Alex Johnson",
                        optional: true,
                        submitLabel: .done,
                        onSubmit: {
                            if canContinue { onNext() } else { focus = nil }
                        }
                    )
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                    .animation(.spring(response: 0.6).delay(0.25), value: appeared)
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 40)

                WizardGradientCTA(title: "Continue", disabled: !canContinue) { onNext() }
                    .padding(.bottom, 20)
            }
        }
        .formKeyboard()  // Theme.swift: close on scroll + Done key
        .onAppear {
            withAnimation(.spring(response: 0.6)) { appeared = true }
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { iconFloat = true }
            // No auto-focus: the keyboard only appears when the user taps the field,
            // so the page doesn't open squeezed.
        }
    }
}

// MARK: - Step 2: Address + Email

private struct WizardStepTwo: View {
    @Binding var addressLine1: String
    @Binding var city: String
    @Binding var postalCode: String
    @Binding var country: String
    @Binding var email: String
    let onNext: () -> Void
    @State private var appeared = false
    @State private var iconFloat = false
    @FocusState private var focus: WizardField?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Spacer(minLength: 40)

                WizardIcon(systemName: "mappin.and.ellipse", size: 28, iconFloat: iconFloat, appeared: appeared)

                Text("Where are you based?")
                    .appText(.title)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 6)
                    .opacity(appeared ? 1 : 0)

                Text("Clients see this on your invoices")
                    .appText(.detail)
                    .padding(.bottom, 36)
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 14) {
                    WizardInput(icon: "house", field: .street, focus: $focus, label: "Street Address",
                                text: $addressLine1, placeholder: "e.g. 123 Main Street", optional: true,
                                submitLabel: .next, onSubmit: { focus = .city })
                        .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 20)
                        .animation(.spring(response: 0.6).delay(0.1), value: appeared)

                    HStack(spacing: 12) {
                        WizardInput(icon: "building", field: .city, focus: $focus, label: "City",
                                    text: $city, placeholder: "City", optional: true,
                                    submitLabel: .next, onSubmit: { focus = .postal })
                        WizardInput(icon: "number", field: .postal, focus: $focus, label: "Postal",
                                    text: $postalCode, placeholder: "Code", optional: true,
                                    submitLabel: .next, onSubmit: { focus = .country })
                    }
                    .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 20)
                    .animation(.spring(response: 0.6).delay(0.2), value: appeared)

                    WizardInput(icon: "globe", field: .country, focus: $focus, label: "Country",
                                text: $country, placeholder: "e.g. Netherlands", optional: true,
                                submitLabel: .next, onSubmit: { focus = .email })
                        .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 20)
                        .animation(.spring(response: 0.6).delay(0.3), value: appeared)

                    // Email for invoices
                    WizardInput(icon: "envelope", field: .email, focus: $focus, label: "Invoice Email",
                                text: $email, placeholder: "invoices@company.com",
                                optional: true, keyboard: .emailAddress,
                                submitLabel: .done, onSubmit: { focus = nil })
                        .opacity(appeared ? 1 : 0).offset(y: appeared ? 0 : 20)
                        .animation(.spring(response: 0.6).delay(0.4), value: appeared)
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 40)

                VStack(spacing: 8) {
                    WizardGradientCTA(title: "Continue") { onNext() }
                    Button { onNext() } label: {
                        Text("Skip for now")
                            .appText(.detail, color: Theme.Colors.textTertiary)
                    }
                    .buttonStyle(.pressable)
                    .padding(.bottom, 20)
                }
            }
        }
        .formKeyboard()  // Theme.swift: close on scroll + Done key
        .onAppear {
            withAnimation(.spring(response: 0.6)) { appeared = true }
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { iconFloat = true }
        }
    }
}

// MARK: - Step 3: Defaults

private struct WizardStepThree: View {
    @Binding var currency: String
    @Binding var taxRate: String
    @Binding var paymentTerms: String
    @Binding var isSaving: Bool
    @Binding var errorMessage: String
    let onSave: () async -> Void
    @State private var appeared = false
    @State private var iconFloat = false
    @FocusState private var customTaxFocused: Bool

    private let currencies = ["USD", "EUR", "GBP", "CAD", "AUD", "CHF", "SEK", "NOK", "DKK", "PLN"]

    // Payment terms with professional descriptions
    private let termOptions: [(key: String, label: String, desc: String)] = [
        ("Due on Receipt", "Immediate", "Pay upon receipt"),
        ("14 Days", "14 Days", "Due within 14 days"),
        ("Net 15", "15 Days", "Due within 15 days"),
        ("Net 30", "30 Days", "Due within 30 days"),
        ("Net 60", "60 Days", "Due within 60 days"),
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Spacer(minLength: 40)

                WizardIcon(systemName: "checkmark.seal.fill", size: 28, iconFloat: iconFloat, appeared: appeared)

                Text("One last thing")
                    .appText(.title)
                    .padding(.bottom, 6)
                    .opacity(appeared ? 1 : 0)

                Text("Set your defaults. Change anytime in settings.")
                    .appText(.detail)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 36)
                    .opacity(appeared ? 1 : 0)

                // Currency
                VStack(alignment: .leading, spacing: 10) {
                    Text("INVOICE CURRENCY")
                        .appText(.label)
                        .padding(.horizontal, 24)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(currencies.enumerated()), id: \.element) { i, code in
                                let isSelected = currency == code
                                let symbol = Money.symbol(for: code)
                                Button {
                                    withAnimation(.spring(response: 0.3)) { currency = code }
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(symbol)
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundStyle(isSelected ? Theme.Colors.brand : Theme.Colors.textPrimary)
                                        Text(code)
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(isSelected ? Theme.Colors.brand : Theme.Colors.textPrimary)
                                    }
                                    .frame(width: 56, height: 56)
                                    .wizardOption(selected: isSelected, radius: 14)
                                }
                                .buttonStyle(.pressable)
                                .opacity(appeared ? 1 : 0)
                                .animation(.spring(response: 0.5).delay(Double(i) * 0.04), value: appeared)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 2)
                    }
                }
                .padding(.bottom, 24)

                // Tax rate
                VStack(alignment: .leading, spacing: 10) {
                    Text("DEFAULT TAX RATE")
                        .appText(.label)

                    HStack(spacing: 10) {
                        ForEach(["0", "5", "10", "19", "21"], id: \.self) { rate in
                            let isSelected = taxRate == rate || (taxRate.isEmpty && rate == "0")
                            Button {
                                withAnimation(.spring(response: 0.3)) { taxRate = rate }
                            } label: {
                                Text("\(rate)%")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(isSelected ? Theme.Colors.brand : Theme.Colors.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .wizardOption(selected: isSelected, radius: 10)
                            }
                            .buttonStyle(.pressable)
                        }
                    }

                    // Custom rate: the whole row focuses the field on the first tap.
                    HStack(spacing: 8) {
                        Image(systemName: "pencil")
                            .font(.caption)
                            .foregroundStyle(customTaxFocused ? Theme.Colors.brand : Theme.Colors.textSecondary)
                        TextField("Custom rate", text: $taxRate)
                            .font(.subheadline).foregroundStyle(Theme.Colors.textPrimary)
                            .keyboardType(.decimalPad)
                            .focused($customTaxFocused)
                        Text("%")
                            .font(.subheadline.weight(.medium)).foregroundStyle(Theme.Colors.textSecondary)
                    }
                    .themeInput(focused: customTaxFocused)   // Theme.Input
                    .contentShape(Rectangle())
                    .simultaneousGesture(TapGesture().onEnded { customTaxFocused = true })
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)

                // Payment terms
                VStack(alignment: .leading, spacing: 10) {
                    Text("PAYMENT TERMS")
                        .appText(.label)

                    VStack(spacing: 8) {
                        ForEach(termOptions, id: \.key) { option in
                            let isSelected = paymentTerms == option.key
                            Button {
                                withAnimation(.spring(response: 0.3)) { paymentTerms = option.key }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(option.label)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(isSelected ? Theme.Colors.brand : Theme.Colors.textPrimary)
                                        Text(option.desc)
                                            .font(.caption)
                                            .foregroundStyle(Theme.Colors.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.body)
                                        .foregroundStyle(isSelected ? Theme.Colors.brand : Theme.Colors.textTertiary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .wizardOption(selected: isSelected, radius: 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .appText(.caption, color: Theme.Colors.danger)
                        .padding(.horizontal, 24).padding(.bottom, 8)
                }

                VStack(spacing: 8) {
                    WizardGradientCTA(title: "Create My Profile", loading: isSaving) {
                        await onSave()
                    }
                    Button {
                        Task { await onSave() }
                    } label: {
                        Text("Skip for now")
                            .appText(.detail, color: Theme.Colors.textTertiary)
                    }
                    .buttonStyle(.pressable)
                    .padding(.bottom, 20)
                }
            }
        }
        .formKeyboard()  // Theme.swift: close on scroll + Done key
        .onAppear {
            withAnimation(.spring(response: 0.6)) { appeared = true }
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { iconFloat = true }
        }
    }
}

// MARK: - Input Field

private struct WizardInput: View {
    let icon: String
    let field: WizardField
    var focus: FocusState<WizardField?>.Binding
    let label: String
    @Binding var text: String
    var placeholder: String = ""
    var optional: Bool = false
    var keyboard: UIKeyboardType = .default
    var submitLabel: SubmitLabel = .next
    var onSubmit: () -> Void = {}

    private var isFocused: Bool { focus.wrappedValue == field }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(label)
                    .appText(.caption)
                if optional {
                    Text("optional")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(isFocused ? Theme.Colors.brand : Theme.Colors.textSecondary)
                    .frame(width: 20)
                TextField(placeholder, text: $text)
                    .font(.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .keyboardType(keyboard)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(keyboard == .emailAddress ? .never : .words)
                    .focused(focus, equals: field)
                    .submitLabel(submitLabel)
                    .onSubmit(onSubmit)
            }
            .themeInput(focused: isFocused)   // Theme.Input
        }
    }
}

// MARK: - Gradient CTA

private struct WizardGradientCTA: View {
    let title: String
    var disabled: Bool = false
    var loading: Bool = false
    let action: () async -> Void

    var body: some View {
        Button { Task { await action() } } label: {
            if loading {
                ProgressView().tint(Theme.Colors.onBrand)
            } else {
                Text(title)
            }
        }
        .buttonStyle(.primary)   // Theme.swift: same CTA as everywhere else
        .disabled(disabled || loading)
        .padding(.horizontal, Theme.Spacing.page)
    }
}

// Keyboard helper `hideKeyboard()` lives in Components/Theme.swift.
