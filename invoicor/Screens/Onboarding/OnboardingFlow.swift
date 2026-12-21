// =================================================================
// FILE: Screens/Onboarding/OnboardingFlow.swift
// =================================================================
// Dynamic onboarding: draws whatever steps OnboardingManager got from
// GET /accounts/onboarding/flow/ (or the built-in copy). Nothing here
// depends on step ids, texts or the number of steps.
//
// - Info pages: centered hero + the step's CTA button (swipe also works).
// - Choice pages: layout adapts to the content (big cards / list / grid).
//   Single choice moves on by itself; multi choice shows a Continue bar.
// - Top: segmented progress ("Step x of y" counts the pages this user sees).

import SwiftUI
import UIKit

// MARK: - Brand Colors
private extension Color {
    static let brandBlue = Color(red: 0.23, green: 0.51, blue: 0.96)
    static let brandIndigo = Color(red: 0.35, green: 0.34, blue: 0.84)
}

private let brandGradient = LinearGradient(
    colors: [Color.brandBlue, Color.brandIndigo], startPoint: .leading, endPoint: .trailing
)

// MARK: - Flow Container

struct OnboardingFlow: View {
    private var ob = OnboardingManager.shared
    @State private var showLogin = false
    /// Edge the next page slides in from (trailing = forward, leading = back).
    @State private var insertionEdge: Edge = .trailing
    /// True while a finger is dragging (> 10 pt), so a swipe never counts as a tap.
    @State private var isDragging = false
    /// When the last drag ended; taps right after a drag are ignored too.
    @State private var lastDragEnd = Date.distantPast

    var body: some View {
        ZStack {
            AmbientBackground()

            if ob.flow == nil {
                ProgressView()
            } else {
                VStack(spacing: 0) {
                    topBar
                    ZStack {
                        if let page = ob.currentPage {
                            pageView(page)
                                .id(page.id)
                                .transition(.asymmetric(
                                    insertion: .move(edge: insertionEdge).combined(with: .opacity),
                                    removal: .move(edge: insertionEdge == .trailing ? .leading : .trailing)
                                        .combined(with: .opacity)
                                ))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .simultaneousGesture(swipeGesture)
            }
        }
        .task { await ob.loadFlow() }
        .sheet(isPresented: $showLogin) { LoginScreen() }
        .sheet(isPresented: Binding(get: { ob.isFinished }, set: { ob.isFinished = $0 })) {
            RegisterScreen()
        }
    }

    // MARK: Top Bar

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack {
                if ob.pageIndex > 0 {
                    Button { goBack() } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.primary.opacity(0.75))  // U10: readable in dark mode
                            .frame(width: 36, height: 36)
                    }
                    .accessibilityLabel("Back")
                } else {
                    Color.clear.frame(width: 36, height: 36)
                }

                Spacer()

                if let page = ob.currentPage, !page.step.required {
                    Button("Skip") { goSkip() }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                } else if ob.pageIndex == 0 {
                    Button("Log in") { showLogin = true }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            // U2: progress counts questions only; hidden on the welcome and result pages.
            if let question = ob.currentQuestionIndex {
                ProgressSegments(count: ob.questionCount, current: question)

                Text("Step \(question + 1) of \(ob.questionCount)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
        }
        .animation(.snappy, value: ob.currentQuestionIndex)
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    // MARK: Pages

    @ViewBuilder
    private func pageView(_ page: FlowPage) -> some View {
        switch page.step.kind {
        case .info:
            InfoPageView(
                title: ob.title(for: page),
                bodyText: ob.body(for: page),
                imageURL: page.step.imageUrl.flatMap(URL.init(string:)),
                templateSlug: page.step.templatePreview ? (ob.chosenTemplateId ?? "classic") : nil,
                showsLogo: ob.pageIndex == 0,
                cta: page.step.cta ?? "Continue",
                onContinue: goForward
            )
        case .singleChoice, .multiChoice:
            ChoicePageView(
                title: ob.title(for: page),
                bodyText: ob.body(for: page),
                options: ob.options(for: page),
                layout: page.step.layout,
                isMulti: page.step.kind == .multiChoice,
                isSelected: { ob.isSelected($0, on: page) },
                isDisabled: { ob.isDisabled($0, on: page) },
                hasSubOptions: { !page.isSubPage && !$0.subOptions.isEmpty },
                showsContinue: showsContinue(on: page),
                reservesBottomBar: page.step.kind == .multiChoice || !page.step.autoAdvance,
                canContinue: ob.canContinue(page),
                cta: page.step.cta ?? "Continue",
                onSelect: { option in select(option, on: page) },
                onContinue: goForward
            )
        case .none:
            EmptyView()  // unknown types are filtered out by the manager
        }
    }

    /// Multi choice: bar appears after the first pick. Single choice: only without auto-advance.
    private func showsContinue(on page: FlowPage) -> Bool {
        if page.step.kind == .multiChoice { return ob.selectionCount(on: page) > 0 }
        return !page.step.autoAdvance && ob.canContinue(page)
    }

    // MARK: Navigation

    private func select(_ option: FlowOption, on page: FlowPage) {
        // T1: a swipe that starts on an option must not select it. The button fires on
        // release, which can come just before or just after the drag ends.
        guard !isDragging, Date().timeIntervalSince(lastDragEnd) > 0.35 else { return }
        let autoAdvance = withAnimation(.snappy) { ob.select(option, on: page) }
        guard autoAdvance else { return }
        // Short pause so the user sees their choice highlighted before moving on.
        Task {
            try? await Task.sleep(for: .milliseconds(280))
            if ob.currentPage?.id == page.id { goForward() }
        }
    }

    private func goForward() {
        navigate(edge: .trailing) { ob.advance() }
    }

    private func goSkip() {
        navigate(edge: .trailing) { ob.skip() }
    }

    private func goBack() {
        navigate(edge: .leading) { ob.back() }
    }

    /// Sets the slide direction first, then changes the page on the next run loop,
    /// so the outgoing page picks up the new direction for its removal animation.
    private func navigate(edge: Edge, _ change: @escaping () -> Void) {
        insertionEdge = edge
        Task { @MainActor in
            withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) { change() }
        }
    }

    /// Swipe left = forward (only when the page allows it), swipe right = back.
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { _ in
                if !isDragging { isDragging = true }
            }
            .onEnded { value in
                isDragging = false
                lastDragEnd = Date()
                let dx = value.translation.width
                guard abs(dx) > abs(value.translation.height) * 1.5 else { return }
                if dx < -60, let page = ob.currentPage, ob.canContinue(page) {
                    goForward()
                } else if dx > 60, ob.pageIndex > 0 {
                    goBack()
                }
            }
    }
}

// MARK: - Progress Segments

private struct ProgressSegments: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(count, 1), id: \.self) { i in
                Capsule()
                    .fill(i <= current
                          ? AnyShapeStyle(brandGradient)
                          : AnyShapeStyle(Color(.systemGray4)))  // U10: visible in dark mode too
                    .frame(height: 4)
            }
        }
        .animation(.spring(response: 0.4), value: current)
        .animation(.spring(response: 0.4), value: count)
        .accessibilityElement()
        .accessibilityLabel("Step \(current + 1) of \(count)")
    }
}

// MARK: - Info Page

private struct InfoPageView: View {
    let title: String
    let bodyText: String?
    let imageURL: URL?
    let templateSlug: String?
    let showsLogo: Bool
    let cta: String
    let onContinue: () -> Void

    @State private var appeared = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 20) {
                    if let templateSlug {
                        TemplatePreviewCard(slug: templateSlug)
                    } else if let imageURL {
                        AsyncImage(url: imageURL) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFit()
                            }
                            // Failed or loading: show the page without the image.
                        }
                        .frame(maxHeight: 220)
                    } else if showsLogo {
                        Image("AppLogo")
                            .resizable().scaledToFit()
                            .frame(width: 88, height: 88)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                            .shadow(color: Color.brandBlue.opacity(0.25), radius: 16, y: 6)
                    }

                    Text(title)
                        .font(.largeTitle.weight(.bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    if let bodyText {
                        Text(bodyText)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center)

            FlowCTA(title: cta, action: onContinue)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
        .onAppear { withAnimation(.spring(response: 0.6).delay(0.05)) { appeared = true } }
    }
}

/// The chosen invoice template, rendered from the existing preview endpoint.
private struct TemplatePreviewCard: View {
    let slug: String
    @State private var html: String?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemBackground))
            if let html {
                // TemplateThumbView scales for a 160 pt wide frame; enlarge afterwards.
                TemplateThumbView(html: html)
                    .frame(width: 160, height: 226)
            } else {
                ProgressView()
            }
        }
        .frame(width: 160, height: 226)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .scaleEffect(1.3)
        .frame(width: 208, height: 294)
        .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        .accessibilityLabel("Preview of your invoice template")
        .task(id: slug) {
            html = try? await APIClient.shared.requestRaw(
                path: "/invoices/templates/\(slug)/preview/", auth: false
            )
        }
    }
}

// MARK: - Choice Page

private struct ChoicePageView: View {
    let title: String
    let bodyText: String?
    let options: [FlowOption]
    let layout: String?
    let isMulti: Bool
    let isSelected: (FlowOption) -> Bool
    let isDisabled: (FlowOption) -> Bool
    let hasSubOptions: (FlowOption) -> Bool
    let showsContinue: Bool
    /// Pages that can show a Continue bar keep room for it from the start (U4: no jump).
    let reservesBottomBar: Bool
    let canContinue: Bool
    let cta: String
    let onSelect: (FlowOption) -> Void
    let onContinue: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private static let bottomBarHeight: CGFloat = 92

    /// How dense the options are drawn, decided by how much content there is.
    private enum Density { case cards, list, grid }

    private var density: Density {
        if typeSize.isAccessibilitySize { return .list }        // big text: always rows
        if layout == "grid" && options.count > 4 { return .grid }
        if options.count <= 4 { return .cards }                  // few options: big and centered
        return .list
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: density == .cards ? 28 : 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title)
                            .font(density == .cards ? .largeTitle.weight(.bold) : .title.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                        if let bodyText {
                            Text(bodyText)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                    }
                    optionsView
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, reservesBottomBar ? Self.bottomBarHeight + 20 : 20)
                .frame(maxWidth: .infinity, minHeight: geo.size.height,
                       alignment: density == .cards ? .center : .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        // Overlay (not a safe-area inset), so the content doesn't move when the bar appears.
        .overlay(alignment: .bottom) {
            if showsContinue {
                FlowCTA(title: cta, action: onContinue)
                    .disabled(!canContinue)
                    .opacity(canContinue ? 1 : 0.5)
                    .padding(.horizontal, 24)
                    .padding(.top, 28)
                    .padding(.bottom, 12)
                    // U5: soft fade into the page instead of a grey band.
                    .background(
                        LinearGradient(
                            stops: [.init(color: Color(.systemBackground).opacity(0), location: 0),
                                    .init(color: Color(.systemBackground), location: 0.4)],
                            startPoint: .top, endPoint: .bottom
                        )
                        .ignoresSafeArea(edges: .bottom)
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: showsContinue)
    }

    @ViewBuilder
    private var optionsView: some View {
        switch density {
        case .grid:
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                      spacing: 12) {
                ForEach(options) { option in optionButton(option, style: .grid) }
            }
        case .cards:
            VStack(spacing: 14) {
                ForEach(options) { option in optionButton(option, style: .card) }
            }
        case .list:
            VStack(spacing: 10) {
                ForEach(options) { option in optionButton(option, style: .row) }
            }
        }
    }

    private func optionButton(_ option: FlowOption, style: OptionButton.Style) -> some View {
        OptionButton(
            option: option,
            style: style,
            isSelected: isSelected(option),
            isDisabled: isDisabled(option),
            isMulti: isMulti,
            hasSubOptions: hasSubOptions(option),
            action: { onSelect(option) }
        )
    }
}

// MARK: - Option Button

private struct OptionButton: View {
    enum Style { case card, row, grid }

    let option: FlowOption
    let style: Style
    let isSelected: Bool
    let isDisabled: Bool
    let isMulti: Bool
    let hasSubOptions: Bool
    let action: () -> Void

    /// SF Symbol from the API, only if this iOS version knows it.
    private var iconName: String? {
        guard let icon = option.icon, UIImage(systemName: icon) != nil else { return nil }
        return icon
    }

    var body: some View {
        Button(action: action) {
            Group {
                if style == .grid { gridContent } else { rowContent }
            }
            .frame(maxWidth: .infinity, alignment: style == .grid ? .center : .leading)
            .background(
                RoundedRectangle(cornerRadius: style == .card ? 18 : 14)
                    .fill(isSelected ? Color.brandBlue.opacity(0.12) : Color(.secondarySystemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: style == .card ? 18 : 14)
                    .stroke(isSelected ? Color.brandBlue : Color.clear, lineWidth: 2)
            )
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PressableStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.4 : 1)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var rowContent: some View {
        HStack(spacing: 14) {
            if let iconName {
                Image(systemName: iconName)
                    .font(style == .card ? .title2 : .body.weight(.semibold))
                    .foregroundStyle(Color.brandBlue)
                    .frame(width: style == .card ? 44 : 32, height: style == .card ? 44 : 32)
                    .background(Color.brandBlue.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            Text(option.label)
                .font(style == .card ? .title3.weight(.semibold) : .body.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            trailingIndicator
        }
        .padding(.horizontal, 16)
        .padding(.vertical, style == .card ? 22 : 15)
    }

    private var gridContent: some View {
        VStack(spacing: 8) {
            if let iconName {
                Image(systemName: iconName)
                    .font(.title2)
                    .foregroundStyle(isSelected ? Color.brandBlue : .primary)
            }
            Text(option.label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 14)
        .frame(minHeight: 84)
    }

    @ViewBuilder
    private var trailingIndicator: some View {
        if isMulti {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.brandBlue : Color.secondary.opacity(0.5))
        } else if hasSubOptions {
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        } else if isSelected {
            Image(systemName: "checkmark")
                .font(.body.weight(.bold))
                .foregroundStyle(Color.brandBlue)
        }
    }
}

/// Slight shrink on press, so taps feel physical.
private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - CTA Button

private struct FlowCTA: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
                .background(brandGradient)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: Color.brandBlue.opacity(0.3), radius: 16, y: 6)
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Ambient Background

private struct AmbientBackground: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        ZStack {
            Color(.systemBackground)
            Circle()
                .fill(RadialGradient(colors: [Color.brandBlue.opacity(0.08), .clear],
                                     center: .center, startRadius: 20, endRadius: 200))
                .frame(width: 400, height: 400)
                .offset(x: 120 + sin(phase * 0.7) * 30, y: -200 + cos(phase * 0.5) * 20)
            Circle()
                .fill(RadialGradient(colors: [Color.brandIndigo.opacity(0.06), .clear],
                                     center: .center, startRadius: 20, endRadius: 180))
                .frame(width: 360, height: 360)
                .offset(x: -140 + cos(phase * 0.6) * 25, y: 280 + sin(phase * 0.8) * 15)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                phase = .pi * 2
            }
        }
    }
}

// MARK: - Preview (built-in flow in Debug)

#Preview {
    OnboardingFlow()
}
