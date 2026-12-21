// Core/Money.swift
// The ONE place for showing and reading money and amounts (fix list #19, I11, I18).
//
// Showing: always in the invoice's currency, written the way the user's region writes it.
//   Money.format(54.45, currency: "EUR")        → "€ 54,45" (NL)  /  "€54.45" (EN)
//   Money.format("54.45", currency: "EUR")      → same, from an API string
//   Money.format(54, currency: "EUR", cents: false) → "€ 54"
//   Money.compact(12500, currency: "EUR")       → "€ 12,5k" (charts, stat tiles)
//   Money.symbol(for: "EUR")                    → "€"
//
// Reading what the user typed: accepts "45,50", "45.50", "1.234,56", "1,234.56", "€ 45".
//   Money.parse("45,50")      → 45.5
//   Money.apiString("45,50")  → "45.50"   (what we send to the API; never a comma)
//   Money.inputString(45.5)   → "45,50" (NL) / "45.50" (EN)  (to put a value in a text field)

import Foundation

enum Money {

    // MARK: - Showing

    /// An amount in a currency, written for the user's region.
    static func format(_ amount: Double, currency: String, cents: Bool = true, locale: Locale = .current) -> String {
        let style = Decimal.FormatStyle.Currency(code: normalized(currency), locale: locale)
            .precision(.fractionLength(cents ? 2 : 0))
        return Decimal(amount).formatted(style)
    }

    /// Same, for amounts that come from the API as strings ("54.45").
    static func format(_ amount: String, currency: String, cents: Bool = true, locale: Locale = .current) -> String {
        format(apiDouble(amount), currency: currency, cents: cents, locale: locale)
    }

    /// Short form for charts and stat tiles: "€ 950", "€ 1,2k", "€ 12,5k", "€ 1,3M".
    static func compact(_ amount: Double, currency: String, locale: Locale = .current) -> String {
        let magnitude = abs(amount)
        let (value, suffix): (Double, String) =
            magnitude >= 1_000_000 ? (amount / 1_000_000, "M") :
            magnitude >= 1_000     ? (amount / 1_000, "k") : (amount, "")
        guard !suffix.isEmpty else { return format(amount, currency: currency, cents: false, locale: locale) }
        let number = value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
        // Put the number where the currency format puts it (symbol before or after), then add k/M.
        let sample = format(1, currency: currency, cents: false, locale: locale)
        return sample.replacingOccurrences(of: "1", with: number + suffix)
    }

    /// The currency's symbol ("€", "$", "£", "CHF") as the user's region writes it.
    static func symbol(for currency: String, locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        formatter.currencyCode = normalized(currency)
        return formatter.currencySymbol
    }

    // MARK: - Reading user input

    /// Reads a typed amount in either notation. Returns nil when there's no number.
    ///
    /// Rules: spaces, currency symbols and letters are ignored. If both "," and "." appear, the
    /// last one is the decimal separator. If only one kind appears once, it's the decimal separator
    /// (so "45,5" and "45.5" both mean 45.5). If it appears several times, it's a thousands separator.
    static func parse(_ text: String) -> Double? {
        let kept = text.filter { $0.isNumber || $0 == "," || $0 == "." || $0 == "-" }
        guard kept.contains(where: \.isNumber) else { return nil }

        let commas = kept.filter { $0 == "," }.count
        let dots = kept.filter { $0 == "." }.count
        var cleaned = kept

        if commas > 0 && dots > 0 {
            // "1.234,56" or "1,234.56": the later separator is the decimal one.
            let lastComma = kept.lastIndex(of: ",")!, lastDot = kept.lastIndex(of: ".")!
            let decimal: Character = lastComma > lastDot ? "," : "."
            let grouping: Character = decimal == "," ? "." : ","
            cleaned = kept.filter { $0 != grouping }.map { $0 == decimal ? "." : $0 }.reduce(into: "") { $0.append($1) }
        } else if commas > 1 {
            cleaned = kept.filter { $0 != "," }
        } else if dots > 1 {
            cleaned = kept.filter { $0 != "." }
        } else if commas == 1 {
            cleaned = kept.replacingOccurrences(of: ",", with: ".")
        }
        return Double(cleaned)
    }

    /// A typed amount as the API expects it: dot decimal, two decimals ("45.50"). Empty or
    /// unreadable input becomes `fallback`.
    static func apiString(_ text: String, fallback: String = "0") -> String {
        guard let value = parse(text) else { return fallback }
        return apiString(value)
    }

    /// A number as the API expects it ("45.50").
    static func apiString(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    /// A value for a text field, in the user's notation ("45,50" in NL). Whole numbers without
    /// decimals ("21") so a tax rate doesn't show as "21,00".
    static func inputString(_ value: Double, locale: Locale = .current) -> String {
        let whole = value.rounded() == value
        return value.formatted(.number.precision(.fractionLength(whole ? 0 : 2)).grouping(.never).locale(locale))
    }

    /// Same, from an API string ("21.00" → "21", "45.50" → "45,50" in NL).
    static func inputString(_ apiValue: String, locale: Locale = .current) -> String {
        guard !apiValue.isEmpty, let value = Double(apiValue) else { return apiValue }
        return inputString(value, locale: locale)
    }

    /// Placeholder for an amount field: "0,00" (NL) / "0.00" (EN).
    static var amountPlaceholder: String {
        0.0.formatted(.number.precision(.fractionLength(2)).locale(.current))
    }

    // MARK: - Helpers

    /// API amounts always use a dot ("54.45").
    static func apiDouble(_ text: String) -> Double { Double(text) ?? parse(text) ?? 0 }

    private static func normalized(_ currency: String) -> String {
        let code = currency.trimmingCharacters(in: .whitespaces).uppercased()
        return code.count == 3 ? code : "EUR"
    }
}
