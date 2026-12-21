// =================================================================
// FILE: Components/Theme.swift
// =================================================================
// Invoicor design system: the ONE place for brand colors, gradients,
// typography, spacing, corner radius, shadows and button styles.
// Think of it as the app's CSS: screens use these names, never raw values.
//
// Usage:
//   Text("Your invoices").appText(.title)
//   Button("Continue") { … }.buttonStyle(.primary)
//   VStack { … }.padding(Theme.Spacing.l).themeCard()
//   someView.themeShadow(.subtle)
//   Color: Theme.Colors.brand, Theme.Colors.background, Theme.Colors.surface …
//
// Light and dark mode are set per color below (light: …, dark: …).
// Change a value here and every screen that uses it follows.

import SwiftUI
import UIKit

enum Theme {

    // MARK: - Colors

    enum Colors {
        // Brand: CTA blue, with a deeper shade for a subtle gradient.
        static let brand      = Color(light: 0x2F6BF2, dark: 0x4A80F5)
        static let brandDeep  = Color(light: 0x2556D9, dark: 0x3A6EE6)
        /// Text and icons on top of the brand color.
        static let onBrand    = Color.white
        /// Light brand tint for selected rows, chips, icon backgrounds.
        static let brandSoft  = Color(light: 0xEAF0FE, dark: 0x1A2540)

        // Backgrounds
        /// Page background.
        static let background = Color(light: 0xFFFFFF, dark: 0x000000)
        /// Cards, option rows, input backgrounds (one step above the page).
        static let surface    = Color(light: 0xF4F5F8, dark: 0x1C1C1F)
        /// Hairlines and borders.
        static let stroke     = Color(light: 0xE3E5EA, dark: 0x2E2E33)
        /// Disabled button fill.
        static let disabled   = Color(light: 0xE6E8EC, dark: 0x2A2A2E)

        // Text
        static let textPrimary   = Color.primary
        static let textSecondary = Color.secondary
        static let textTertiary  = Color(light: 0x9AA0AA, dark: 0x6E727A)

        // Status
        static let success = Color(light: 0x1E9E5A, dark: 0x34C77B)
        static let warning = Color(light: 0xE08A00, dark: 0xF5A524)
        static let danger  = Color(light: 0xD93A3A, dark: 0xF26161)

        /// The CTA gradient: deliberately subtle (two close shades, top to bottom).
        static var ctaGradient: LinearGradient {
            LinearGradient(colors: [brand, brandDeep], startPoint: .top, endPoint: .bottom)
        }
    }

    // MARK: - Spacing (4-pt grid)

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        /// Horizontal page margin.
        static let page: CGFloat = 24
    }

    // MARK: - Corner Radius

    enum Radius {
        static let s: CGFloat = 8      // inputs, small chips
        static let m: CGFloat = 12     // rows, small cards
        static let l: CGFloat = 16     // buttons, cards
        static let xl: CGFloat = 20    // large cards, sheets
    }

    // MARK: - Inputs (text fields, pickers, search bars)

    /// One look for every input: a soft fill with no border at rest, and a brand border while typing.
    /// Used through `.themeInput(focused:)` / `.themeTextInput()`. Change it here and every field follows.
    enum Input {
        static let fill        = Color(light: 0xF2F3F7, dark: 0x1C1C1F)
        static let border      = Color.clear            // resting border (clear = borderless)
        static let focusBorder = Theme.Colors.brand     // while typing
        static let borderWidth: CGFloat = 2
        static let radius      = Theme.Radius.m
        static let paddingH: CGFloat = 14
        static let paddingV: CGFloat = 12
        /// Smaller padding for inline fields (tax %, search bars).
        static let compactPaddingH: CGFloat = 10
        static let compactPaddingV: CGFloat = 8
        /// Space between a field's label and the field.
        static let labelSpacing: CGFloat = 6
    }

    // MARK: - Shadows (kept light on purpose: premium = barely there)

    enum Shadow {
        case none
        /// Cards and floating elements.
        case subtle
        /// Primary buttons: a faint brand-colored lift.
        case button
        /// Elements that float above content (previews, popovers).
        case raised

        fileprivate var spec: (color: Color, radius: CGFloat, y: CGFloat) {
            switch self {
            case .none:   return (.clear, 0, 0)
            case .subtle: return (.black.opacity(0.05), 8, 2)
            case .button: return (Theme.Colors.brand.opacity(0.18), 8, 3)
            case .raised: return (.black.opacity(0.10), 16, 6)
            }
        }
    }
}

// MARK: - Typography

/// Named text styles. Built on Dynamic Type text styles, so they scale with the user's text size.
enum AppTextStyle {
    /// Big page titles (onboarding, empty states).
    case display
    /// Screen and section titles.
    case title
    /// Card titles, emphasized rows.
    case headline
    /// Normal reading text.
    case body
    /// Body text with emphasis (option labels, amounts).
    case bodyStrong
    /// Supporting text under a title.
    case subtitle
    /// Secondary row text and metadata (client email, invoice date).
    case detail
    /// Amounts and stats (rounded, even-width digits).
    case number
    /// Small helper text, timestamps.
    case caption
    /// Small uppercase section labels ("PAYMENT TERMS").
    case label
    /// Text inside buttons.
    case button

    var font: Font {
        switch self {
        case .display:    return .largeTitle.weight(.bold)
        case .title:      return .title2.weight(.bold)
        case .headline:   return .headline
        case .body:       return .body
        case .bodyStrong: return .body.weight(.semibold)
        case .subtitle:   return .body
        case .detail:     return .subheadline
        case .number:     return .title2.weight(.bold).monospacedDigit()
        case .caption:    return .footnote
        case .label:      return .caption.weight(.semibold)
        case .button:     return .body.weight(.semibold)
        }
    }

    var color: Color {
        switch self {
        case .subtitle, .detail, .caption, .label: return Theme.Colors.textSecondary
        default:                          return Theme.Colors.textPrimary
        }
    }
}

extension View {
    /// Applies a named text style: font, color and (for labels) letter spacing.
    /// Pass `color` for status or on-brand text (e.g. `Theme.Colors.danger`, `Theme.Colors.onBrand`);
    /// don't add `.foregroundStyle` after `.appText`, it won't override the style's color.
    func appText(_ style: AppTextStyle, color: Color? = nil) -> some View {
        modifier(AppTextModifier(style: style, color: color ?? style.color))
    }

    /// The standard card: surface background with the medium-large corner radius.
    func themeCard(radius: CGFloat = Theme.Radius.l) -> some View {
        background(Theme.Colors.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// The standard input look (fill, corners, padding, focus border). Pass `focused` when you
    /// track focus yourself; for a plain TextField use `.themeTextInput()`, which tracks it for you.
    func themeInput(focused: Bool = false, compact: Bool = false) -> some View {
        modifier(ThemeInputStyle(focused: focused, compact: compact))
    }

    /// `.themeInput()` for a single TextField/SecureField: shows the brand border while it's focused.
    func themeTextInput(compact: Bool = false) -> some View {
        modifier(ThemeTextInputModifier(compact: compact))
    }

    /// Solid page background for sheets. On iOS 26 sheets default to a light grey glass that
    /// is close to the input fill, which made fields nearly invisible. Apply on the sheet's root view.
    func themeSheet() -> some View {
        presentationBackground(Theme.Colors.background)
    }

    /// One of the named shadows.
    func themeShadow(_ shadow: Theme.Shadow) -> some View {
        let spec = shadow.spec
        return self.shadow(color: spec.color, radius: spec.radius, y: spec.y)
    }
}

private struct ThemeInputStyle: ViewModifier {
    let focused: Bool
    let compact: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Input.radius, style: .continuous)
        content
            .padding(.horizontal, compact ? Theme.Input.compactPaddingH : Theme.Input.paddingH)
            .padding(.vertical, compact ? Theme.Input.compactPaddingV : Theme.Input.paddingV)
            .background(Theme.Input.fill, in: shape)
            .overlay(shape.strokeBorder(focused ? Theme.Input.focusBorder : Theme.Input.border,
                                        lineWidth: Theme.Input.borderWidth))
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}

private struct ThemeTextInputModifier: ViewModifier {
    let compact: Bool
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .focused($isFocused)
            .themeInput(focused: isFocused, compact: compact)
    }
}

private struct AppTextModifier: ViewModifier {
    let style: AppTextStyle
    let color: Color

    func body(content: Content) -> some View {
        if style == .label {
            content
                .font(style.font)
                .foregroundStyle(color)
                .textCase(.uppercase)
                .tracking(0.6)
        } else if style == .number {
            content
                .font(style.font)
                .fontDesign(.rounded)
                .foregroundStyle(color)
        } else {
            content
                .font(style.font)
                .foregroundStyle(color)
        }
    }
}

// MARK: - Button Styles

/// Main action: brand blue with a subtle gradient, light lift, gentle press.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTextStyle.button.font)
            .foregroundStyle(isEnabled ? Theme.Colors.onBrand : Theme.Colors.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background {
                RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous)
                    .fill(isEnabled ? AnyShapeStyle(Theme.Colors.ctaGradient) : AnyShapeStyle(Theme.Colors.disabled))
            }
            .themeShadow(isEnabled ? .button : .none)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Second action: quiet surface button with a hairline border.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTextStyle.button.font)
            .foregroundStyle(isEnabled ? Theme.Colors.textPrimary : Theme.Colors.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Theme.Colors.surface,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.l, style: .continuous)
                    .stroke(Theme.Colors.stroke, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// Tappable cards and option rows: slight shrink on press, no other styling.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}

// MARK: - Light/Dark Color Helper

nonisolated extension Color {
    /// A color with separate light- and dark-mode values, as hex (0xRRGGBB).
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

nonisolated private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Keyboard

extension View {
    /// Closes the keyboard (used when moving between steps or tapping outside fields).
    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// Standard keyboard behaviour for a form's ScrollView:
    /// - any scroll closes the keyboard (more reliable than `.interactively`, which needs the drag
    ///   to reach the keyboard);
    /// - a "Done" button above the keyboard, so number and phone pads (no Return key) can close too.
    /// Apply once per screen, on the ScrollView inside a NavigationStack (the keyboard toolbar needs one).
    func formKeyboard() -> some View {
        self
            .scrollDismissesKeyboard(.immediately)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { hideKeyboard() }
                        .fontWeight(.semibold)
                }
            }
    }
}

// MARK: - Tap Outside to Close the Keyboard

/// App-wide: tapping anywhere that isn't a text field closes the keyboard.
/// Installed once on the root view (InvoicorApp). It adds one tap recognizer to the window,
/// which also covers sheets and full-screen covers.
///
/// It never blocks other touches (cancelsTouchesInView = false, recognizes simultaneously),
/// so the button, row or next field you tap still gets that same tap.
/// - Taps on a text field or text view are ignored, so focus moves straight to the new field.
/// - If the tap itself moved focus (e.g. a row that focuses its field), the keyboard stays.
struct KeyboardDismissOnTap: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { InstallerView() }
    func updateUIView(_ uiView: UIView, context: Context) {}

    private final class InstallerView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let window { KeyboardTapHandler.shared.install(on: window) }
        }
    }
}

private final class KeyboardTapHandler: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardTapHandler()

    private var installedWindows: [ObjectIdentifier] = []
    /// The field that was being edited when the current tap began.
    private weak var editingAtTouchBegin: UIResponder?

    func install(on window: UIWindow) {
        let id = ObjectIdentifier(window)
        guard !installedWindows.contains(id) else { return }
        installedWindows.append(id)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        window.addGestureRecognizer(tap)
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        // Only close if something was being edited and this tap didn't move focus elsewhere.
        guard let editing = editingAtTouchBegin, UIResponder.currentFirstResponder === editing else { return }
        recognizer.view?.endEditing(true)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // Ignore taps on (or inside) text inputs.
        var view = touch.view
        while let current = view {
            if current is UITextField || current is UITextView { return false }
            view = current.superview
        }
        editingAtTouchBegin = UIResponder.currentFirstResponder
        return editingAtTouchBegin != nil
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

private extension UIResponder {
    private static weak var found: UIResponder?

    /// The current first responder (the active text field), if any.
    static var currentFirstResponder: UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(captureFirstResponder), to: nil, from: nil, for: nil)
        return found
    }

    @objc private func captureFirstResponder() { UIResponder.found = self }
}
