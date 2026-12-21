// =================================================================
// FILE: Core/OnboardingManager.swift
// =================================================================
// Server-driven onboarding (1.7.0).
// Loads the active onboarding from GET /accounts/onboarding/flow/ once,
// works out the pages the user sees, keeps their answers, fills tokens,
// and remembers the template + sample items for the first invoice.
// If the API can't give a usable flow, the built-in copy of config v1
// (bottom of this file) is drawn by the same screens.
//
// Contract: docs/handoffs/ONBOARDING_FLOW_API_2026-12-21.md

import Foundation
import Observation
import Security
import UIKit
import PostHog

// MARK: - /flow/ Response Models

struct OnboardingFlowResponse: Decodable, Sendable {
    let configVersion: Int
    let configName: String?
    let sessionId: String?
    let locale: String?
    let paywallPosition: String?
    let steps: [FlowStep]

    enum CodingKeys: String, CodingKey {
        case configVersion, configName, sessionId, locale, paywallPosition, steps
    }

    init(configVersion: Int, configName: String?, sessionId: String?, locale: String?,
         paywallPosition: String?, steps: [FlowStep]) {
        self.configVersion = configVersion
        self.configName = configName
        self.sessionId = sessionId
        self.locale = locale
        self.paywallPosition = paywallPosition
        self.steps = steps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        configVersion = try c.decodeIfPresent(Int.self, forKey: .configVersion) ?? 0
        configName = try? c.decodeIfPresent(String.self, forKey: .configName)
        sessionId = try? c.decodeIfPresent(String.self, forKey: .sessionId)
        locale = try? c.decodeIfPresent(String.self, forKey: .locale)
        paywallPosition = try? c.decodeIfPresent(String.self, forKey: .paywallPosition)
        // A step that can't be decoded is dropped instead of failing the whole flow.
        let lossy = (try? c.decodeIfPresent([LossyDecodable<FlowStep>].self, forKey: .steps)) ?? []
        steps = lossy.compactMap(\.value)
    }
}

/// Decodes `T` if it can, otherwise holds nil (keeps one bad element from breaking an array).
private struct LossyDecodable<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

struct FlowStep: Decodable, Sendable, Identifiable {
    enum Kind: String, Sendable {
        case info
        case singleChoice = "single_choice"
        case multiChoice = "multi_choice"
    }

    let id: String
    let type: String
    let required: Bool
    let title: String
    let body: String?
    let cta: String?
    let imageUrl: String?
    // Info steps
    let templatePreview: Bool
    let fallbackTitle: String?
    let fallbackBody: String?
    // Choice steps
    let layout: String?
    let shuffleOptions: Bool
    let options: [FlowOption]
    let autoAdvance: Bool
    let subTitle: String?
    let minSelections: Int?
    let maxSelections: Int?

    /// nil = a type this app version doesn't know → the step is skipped.
    var kind: Kind? { Kind(rawValue: type) }

    enum CodingKeys: String, CodingKey {
        case id, type, required, title, body, cta, imageUrl, templatePreview, fallbackTitle, fallbackBody
        case layout, shuffleOptions, options, autoAdvance, subTitle, minSelections, maxSelections
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        type = try c.decode(String.self, forKey: .type)
        title = try c.decode(String.self, forKey: .title)
        required = (try? c.decodeIfPresent(Bool.self, forKey: .required)) ?? true
        body = try? c.decodeIfPresent(String.self, forKey: .body)
        cta = try? c.decodeIfPresent(String.self, forKey: .cta)
        imageUrl = try? c.decodeIfPresent(String.self, forKey: .imageUrl)
        templatePreview = (try? c.decodeIfPresent(Bool.self, forKey: .templatePreview)) ?? false
        fallbackTitle = try? c.decodeIfPresent(String.self, forKey: .fallbackTitle)
        fallbackBody = try? c.decodeIfPresent(String.self, forKey: .fallbackBody)
        layout = try? c.decodeIfPresent(String.self, forKey: .layout)
        shuffleOptions = (try? c.decodeIfPresent(Bool.self, forKey: .shuffleOptions)) ?? false
        let lossy = (try? c.decodeIfPresent([LossyDecodable<FlowOption>].self, forKey: .options)) ?? []
        options = lossy.compactMap(\.value)
        autoAdvance = (try? c.decodeIfPresent(Bool.self, forKey: .autoAdvance)) ?? true
        subTitle = try? c.decodeIfPresent(String.self, forKey: .subTitle)
        minSelections = try? c.decodeIfPresent(Int.self, forKey: .minSelections)
        maxSelections = try? c.decodeIfPresent(Int.self, forKey: .maxSelections)
    }
}

struct FlowOption: Decodable, Sendable, Identifiable {
    let id: String
    let label: String
    let icon: String?
    let labelSingular: String?
    let labelPlural: String?
    let templateId: String?
    let sampleItems: [FlowSampleItem]
    let subOptions: [FlowOption]

    enum CodingKeys: String, CodingKey {
        case id, label, icon, labelSingular, labelPlural, templateId, sampleItems, subOptions
    }

    /// The "Other" choice the app adds to every trade page (U1). No labels, template
    /// or items of its own, so tokens, template and sample items fall back to the category.
    static let otherTrade = FlowOption(id: "other", label: "Other", icon: "ellipsis")

    init(id: String, label: String, icon: String?) {
        self.id = id
        self.label = label
        self.icon = icon
        labelSingular = nil
        labelPlural = nil
        templateId = nil
        sampleItems = []
        subOptions = []
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decode(String.self, forKey: .label)
        icon = try? c.decodeIfPresent(String.self, forKey: .icon)
        labelSingular = try? c.decodeIfPresent(String.self, forKey: .labelSingular)
        labelPlural = try? c.decodeIfPresent(String.self, forKey: .labelPlural)
        templateId = try? c.decodeIfPresent(String.self, forKey: .templateId)
        let items = (try? c.decodeIfPresent([LossyDecodable<FlowSampleItem>].self, forKey: .sampleItems)) ?? []
        sampleItems = items.compactMap(\.value)
        let subs = (try? c.decodeIfPresent([LossyDecodable<FlowOption>].self, forKey: .subOptions)) ?? []
        subOptions = subs.compactMap(\.value)
    }
}

struct FlowSampleItem: Decodable, Sendable {
    let name: String
    let quantity: Double
    let unitPrice: Double

    enum CodingKeys: String, CodingKey { case name, quantity, unitPrice }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        // The API sends decimals as strings ("45.00"); accept numbers too.
        guard let q = c.flexibleDouble(.quantity), let p = c.flexibleDouble(.unitPrice) else {
            throw DecodingError.dataCorruptedError(forKey: .quantity, in: c, debugDescription: "Invalid number")
        }
        quantity = q
        unitPrice = p
    }
}

private extension KeyedDecodingContainer {
    func flexibleDouble(_ key: Key) -> Double? {
        if let s = try? decode(String.self, forKey: key) { return Double(s) }
        return try? decode(Double.self, forKey: key)
    }
}

// MARK: - Pages

/// One screen in the onboarding. A single-choice option with sub-options
/// adds a second page for the same step (`parent` set, id "<step>.sub").
struct FlowPage: Identifiable, Equatable {
    let step: FlowStep
    let parent: FlowOption?

    var id: String { parent == nil ? step.id : "\(step.id).sub" }
    var isSubPage: Bool { parent != nil }

    static func == (lhs: FlowPage, rhs: FlowPage) -> Bool {
        lhs.id == rhs.id && lhs.parent?.id == rhs.parent?.id
    }
}

/// What the first invoice starts with, chosen during onboarding.
/// Saved until the user has registered and opens the create form.
struct FirstInvoicePrefill: Codable, Sendable {
    struct Item: Codable, Sendable {
        let name: String
        let quantity: Double
        let unitPrice: Double
    }
    let templateId: String?
    let items: [Item]
}

// MARK: - Events (POST /accounts/onboarding/events/, contract §8)

/// Event types the API accepts. Keep in sync with contract §8.
enum OnboardingEventType: String, Codable, Sendable {
    case onboardingStarted = "onboarding_started"
    case stepViewed = "step_viewed"
    case answerSubmitted = "answer_submitted"
    case stepSkipped = "step_skipped"
    case stepBack = "step_back"
    case onboardingFinished = "onboarding_finished"
    case paywallViewed = "paywall_viewed"
    case paywallCloseVisible = "paywall_close_visible"
    case paywallClosed = "paywall_closed"
    case trialStarted = "trial_started"
    case purchaseFailed = "purchase_failed"
    case restoreTapped = "restore_tapped"
    case stepSkippedUnsupported = "step_skipped_unsupported"
}

struct OnboardingEvent: Codable, Sendable {
    struct Answer: Codable, Sendable { let optionIds: [String] }

    let eventId: String
    let type: OnboardingEventType
    let stepId: String?
    let stepType: String?
    let stepIndex: Int?
    let stepCount: Int?
    let clientTs: String
    let answer: Answer?
}

/// An event waiting to be sent, with the onboarding version it belongs to.
private struct QueuedOnboardingEvent: Codable, Sendable {
    let configVersion: Int
    let event: OnboardingEvent
}

private struct OnboardingEventBatch: Encodable {
    let sessionId: String
    let installId: String
    let configVersion: Int
    let appVersion: String
    let locale: String?
    let events: [OnboardingEvent]
}

// MARK: - Existing API Response Models (/link/)

struct OnboardingSessionResponse: Codable, Sendable {
    let sessionId: String
    let icp: String
    let status: String
    let planViewed: String?
    let startedAt: String?
    let userLinked: Bool?
}

struct OnboardingLinkResponse: Codable, Sendable {
    let onboarding: OnboardingSessionResponse?
    let hasBusinessProfile: Bool
}

// MARK: - Manager

@MainActor
@Observable
final class OnboardingManager {
    static let shared = OnboardingManager()

    enum FlowSource: Sendable { case api, builtIn }

    private(set) var flow: OnboardingFlowResponse?
    private(set) var flowSource: FlowSource = .builtIn
    private(set) var pageIndex = 0
    /// step id → chosen option ids (single: [option] or [option, sub-option]; multi: all chosen).
    private(set) var answers: [String: [String]] = [:]
    /// true after the last page → the onboarding view shows registration.
    var isFinished = false

    private var isLoadingFlow = false
    /// Shuffled option order per step, fixed for the whole onboarding.
    private var optionOrder: [String: [String]] = [:]

    private static let prefillKey = "onboarding_first_invoice_prefill"
    private static let queueKey = "onboarding_event_queue"
    private static let maxQueuedEvents = 500
    private static let batchSize = 100

    /// Events not yet accepted by the API (persisted, survives app restarts).
    private var eventQueue: [QueuedOnboardingEvent] = []
    private var isSending = false
    /// Earliest time to try again after a failed send (backoff).
    private var nextSendAttempt = Date.distantPast
    private var retryDelay: TimeInterval = 5

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.queueKey),
           let saved = try? JSONDecoder().decode([QueuedOnboardingEvent].self, from: data) {
            eventQueue = saved
        }
        // Send leftovers from an earlier run, and flush whenever the app goes to the background.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            await self?.flushEvents()
        }
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification) {
                await self?.flushInBackground()
            }
        }
    }

    // MARK: Identity

    var sessionId: String {
        if let existing = UserDefaults.standard.string(forKey: "onboarding_session_id") {
            return existing
        }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: "onboarding_session_id")
        return id
    }

    /// Kept in the Keychain so it survives a reinstall.
    var installId: String { InstallID.value }

    var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    // MARK: Derived State

    /// Steps this app version can draw (unknown types are skipped).
    private var steps: [FlowStep] { flow?.steps.filter { $0.kind != nil } ?? [] }

    /// The pages this user sees, given their answers so far.
    var pages: [FlowPage] {
        var result: [FlowPage] = []
        for step in steps {
            result.append(FlowPage(step: step, parent: nil))
            if step.kind == .singleChoice, let option = chosenOption(for: step), !option.subOptions.isEmpty {
                result.append(FlowPage(step: step, parent: option))
            }
        }
        return result
    }

    var currentPage: FlowPage? {
        let all = pages
        return all.indices.contains(pageIndex) ? all[pageIndex] : nil
    }

    /// Progress slots shown to the user (U2): one per question, plus a slot for the trade page
    /// whenever a step has sub-options, reserved up front so the total never jumps.
    /// Info pages (welcome, result) don't count. Events still use page index/count (contract §8).
    private var questionSlots: [String] {
        var slots: [String] = []
        for step in steps where step.kind == .singleChoice || step.kind == .multiChoice {
            slots.append(step.id)
            if step.kind == .singleChoice, step.options.contains(where: { !$0.subOptions.isEmpty }) {
                slots.append("\(step.id).sub")
            }
        }
        return slots
    }

    var questionCount: Int { questionSlots.count }

    /// 0-based question number of the current page; nil on info pages (no progress shown).
    /// Choosing an option without trades skips its trade slot, so the bar jumps ahead instead.
    var currentQuestionIndex: Int? {
        guard let page = currentPage, page.step.kind != .info else { return nil }
        return questionSlots.firstIndex(of: page.id)
    }

    /// From the flow; built-in and unknown values mean after the first invoice.
    var paywallPosition: AppConfig.PaywallPosition {
        flow?.paywallPosition == "before_first_invoice" ? .beforeFirstInvoice : .afterFirstInvoice
    }

    // MARK: Load

    /// Loads the onboarding once per app run. Any failure → built-in config v1.
    func loadFlow() async {
        guard flow == nil, !isLoadingFlow else { return }
        isLoadingFlow = true
        defer { isLoadingFlow = false }

        if let remote = await fetchFlow(), remote.steps.contains(where: { $0.kind != nil }) {
            apply(remote, source: .api)
        } else {
            apply(Self.builtInFlow, source: .builtIn)
        }
    }

    private func fetchFlow() async -> OnboardingFlowResponse? {
        #if DEBUG
        // Debug builds must not create onboarding sessions in production (contract §1).
        guard AppConfig.useLocalAPI else { return nil }
        #endif

        var components = URLComponents(string: AppConfig.apiBaseURL + "/accounts/onboarding/flow/")
        let query: [(String, String?)] = [
            ("session_id", sessionId),
            ("app_version", appVersion),
            ("locale", Locale.preferredLanguages.first),
            ("platform", "ios"),
            ("install_id", installId),
        ]
        components?.queryItems = query.compactMap { name, value in
            guard let value, !value.isEmpty else { return nil }
            return URLQueryItem(name: name, value: value)
        }
        guard let url = components?.url else { return nil }

        // No token: the endpoint needs no login. Short timeout, no retry (contract §2–3).
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5)
        request.httpMethod = "GET"

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try Self.decoder.decode(OnboardingFlowResponse.self, from: data)
        } catch {
            #if DEBUG
            print("⚠️ [Onboarding] /flow/ failed, using built-in: \(error)")
            #endif
            return nil
        }
    }

    private func apply(_ response: OnboardingFlowResponse, source: FlowSource) {
        flow = response
        flowSource = source
        pageIndex = 0
        answers = [:]
        isFinished = false
        optionOrder = [:]
        // Shuffle once per onboarding; an option with id "other" stays last (contract §5.2).
        for step in response.steps where step.shuffleOptions {
            var ids = step.options.map(\.id).shuffled()
            if let i = ids.firstIndex(of: "other") { ids.append(ids.remove(at: i)) }
            optionOrder[step.id] = ids
        }
        // Report steps this app version can't draw, so Gin sees them in the numbers.
        for step in response.steps where step.kind == nil {
            track(.stepSkippedUnsupported, stepId: step.id, stepType: step.type, includePosition: false)
        }
        if pages.isEmpty {
            finish()
        } else {
            track(.onboardingStarted, includePosition: false)
            trackCurrentPageViewed()
        }
    }

    // MARK: Options & Answers

    /// Options to show on a page, in display order.
    func options(for page: FlowPage) -> [FlowOption] {
        if let parent = page.parent {
            // Always offer "Other" last, so people whose trade isn't listed don't pick a wrong one.
            let hasOther = parent.subOptions.contains { $0.id == FlowOption.otherTrade.id }
            return hasOther ? parent.subOptions : parent.subOptions + [FlowOption.otherTrade]
        }
        guard let order = optionOrder[page.step.id] else { return page.step.options }
        return order.compactMap { id in page.step.options.first { $0.id == id } }
    }

    func isSelected(_ option: FlowOption, on page: FlowPage) -> Bool {
        let ids = answers[page.step.id] ?? []
        if page.isSubPage { return ids.count > 1 && ids[1] == option.id }
        if page.step.kind == .multiChoice { return ids.contains(option.id) }
        return ids.first == option.id
    }

    /// Multi-choice: an unselected option can't be picked once the maximum is reached.
    func isDisabled(_ option: FlowOption, on page: FlowPage) -> Bool {
        guard page.step.kind == .multiChoice, let max = page.step.maxSelections else { return false }
        let ids = answers[page.step.id] ?? []
        return ids.count >= max && !ids.contains(option.id)
    }

    func selectionCount(on page: FlowPage) -> Int {
        page.step.kind == .multiChoice ? (answers[page.step.id]?.count ?? 0) : 0
    }

    /// Records a tap. Returns true when the page should move on by itself (auto-advance).
    @discardableResult
    func select(_ option: FlowOption, on page: FlowPage) -> Bool {
        let stepId = page.step.id
        switch page.step.kind {
        case .multiChoice:
            var ids = answers[stepId] ?? []
            if let i = ids.firstIndex(of: option.id) {
                ids.remove(at: i)
            } else if ids.count < (page.step.maxSelections ?? .max) {
                ids.append(option.id)
            }
            answers[stepId] = ids.isEmpty ? nil : ids
            return false
        case .singleChoice:
            if let parent = page.parent {
                answers[stepId] = [parent.id, option.id]
            } else if answers[stepId]?.first != option.id {
                // A new category replaces the old answer, so its trade page follows the new choice.
                answers[stepId] = [option.id]
            }
            return page.step.autoAdvance
        case .info, .none:
            return false
        }
    }

    /// Whether the user may go on from this page (button enabled / swipe forward allowed).
    func canContinue(_ page: FlowPage) -> Bool {
        let ids = answers[page.step.id] ?? []
        switch page.step.kind {
        case .info, .none: return true
        case .singleChoice: return page.isSubPage ? ids.count > 1 : !ids.isEmpty
        case .multiChoice: return ids.count >= max(page.step.minSelections ?? 1, 1)
        }
    }

    // MARK: Navigation

    func advance() {
        guard let page = currentPage else { return }
        trackAnswerIfComplete(on: page)
        moveForward()
    }

    /// "Skip" on an optional step: the step has no answer.
    func skip() {
        guard let page = currentPage else { return }
        track(.stepSkipped, stepId: page.step.id, stepType: page.step.type)
        answers[page.step.id] = nil
        // Skipping a main page also drops its sub-option page.
        moveForward()
    }

    func back() {
        guard pageIndex > 0, let page = currentPage else { return }
        track(.stepBack, stepId: page.id, stepType: page.step.type)
        pageIndex -= 1
        isFinished = false
        trackCurrentPageViewed()
    }

    private func moveForward() {
        if pageIndex + 1 < pages.count {
            pageIndex += 1
            trackCurrentPageViewed()
        } else {
            finish()
        }
    }

    private func finish() {
        savePrefill()
        if !isFinished { track(.onboardingFinished, includePosition: false) }
        isFinished = true
    }

    // MARK: Event Tracking

    private func trackCurrentPageViewed() {
        guard let page = currentPage else { return }
        // The sub-option page is reported as "<step>.sub" (contract §8).
        track(.stepViewed, stepId: page.id, stepType: page.step.type)
    }

    /// One answer per step: a category with trades is sent from its sub-option page,
    /// with the category first and then the trade (contract §8).
    private func trackAnswerIfComplete(on page: FlowPage) {
        guard page.step.kind == .singleChoice || page.step.kind == .multiChoice,
              let ids = answers[page.step.id], !ids.isEmpty else { return }
        if page.step.kind == .singleChoice, !page.isSubPage,
           let option = chosenOption(for: page.step), !option.subOptions.isEmpty {
            return  // the answer is sent once the trade is picked
        }
        track(.answerSubmitted, stepId: page.step.id, stepType: page.step.type, optionIds: ids)
    }

    /// Paywall events from outside the onboarding pages (RootView).
    func trackPaywall(_ type: OnboardingEventType) {
        track(type, stepType: "paywall", includePosition: false)
    }

    private func track(_ type: OnboardingEventType, stepId: String? = nil, stepType: String? = nil,
                       optionIds: [String]? = nil, includePosition: Bool = true) {
        let event = OnboardingEvent(
            eventId: UUID().uuidString.lowercased(),
            type: type,
            stepId: stepId,
            stepType: stepType,
            stepIndex: includePosition ? pageIndex : nil,
            stepCount: includePosition ? pages.count : nil,
            clientTs: Self.timestampFormatter.string(from: Date()),
            answer: optionIds.map { OnboardingEvent.Answer(optionIds: $0) }
        )
        eventQueue.append(QueuedOnboardingEvent(configVersion: flow?.configVersion ?? 0, event: event))
        if eventQueue.count > Self.maxQueuedEvents {
            eventQueue.removeFirst(eventQueue.count - Self.maxQueuedEvents)
        }
        saveQueue()
        mirrorToPostHog(event)
        Task { await flushEvents() }
    }

    /// Quick charts in PostHog; the API stays the source of truth.
    private func mirrorToPostHog(_ event: OnboardingEvent) {
        #if DEBUG
        return  // Debug builds don't send analytics to production
        #else
        guard event.type == .stepViewed || event.type == .answerSubmitted else { return }
        var properties: [String: Any] = [
            "session_id": sessionId,
            "config_version": flow?.configVersion ?? 0,
            "source": flowSource == .api ? "api" : "built_in",
        ]
        if let v = event.stepId { properties["step_id"] = v }
        if let v = event.stepType { properties["step_type"] = v }
        if let v = event.stepIndex { properties["step_index"] = v }
        if let v = event.stepCount { properties["step_count"] = v }
        if let ids = event.answer?.optionIds { properties["option_ids"] = ids }
        PostHogSDK.shared.capture("onboarding_\(event.type.rawValue)", properties: properties)
        #endif
    }

    private func saveQueue() {
        if let data = try? JSONEncoder().encode(eventQueue) {
            UserDefaults.standard.set(data, forKey: Self.queueKey)
        }
    }

    /// Sends queued events in batches of up to 100.
    /// 2xx → removed. 404 (endpoint not live yet) → dropped, no retry (contract §8).
    /// Network/other errors → kept, retried later with backoff (API ignores duplicate event_ids).
    func flushEvents() async {
        #if DEBUG
        // Debug builds only send to a local API, never to production.
        guard AppConfig.useLocalAPI else { return }
        #endif
        guard !isSending, !eventQueue.isEmpty, Date() >= nextSendAttempt else { return }
        isSending = true
        defer { isSending = false }

        while let first = eventQueue.first {
            // One batch = one onboarding version (the batch carries config_version once).
            let batch = Array(eventQueue.prefix { $0.configVersion == first.configVersion }.prefix(Self.batchSize))
            let ids = Set(batch.map(\.event.eventId))

            switch await sendBatch(batch.map(\.event), configVersion: first.configVersion) {
            case .accepted, .dropped:
                eventQueue.removeAll { ids.contains($0.event.eventId) }
                saveQueue()
                retryDelay = 5
            case .retryLater:
                nextSendAttempt = Date().addingTimeInterval(retryDelay)
                retryDelay = min(retryDelay * 2, 300)
                return
            }
        }
    }

    /// When the user leaves the app, ask iOS for extra time so the last events
    /// (e.g. the page where they quit) are sent before the app is suspended.
    /// Anything still unsent stays saved on the phone and goes out at the next launch.
    private func flushInBackground() async {
        guard !eventQueue.isEmpty else { return }
        nextSendAttempt = .distantPast  // leaving the app: don't wait for a backoff
        let taskId = UIApplication.shared.beginBackgroundTask(withName: "onboarding-events")
        await flushEvents()
        if taskId != .invalid { UIApplication.shared.endBackgroundTask(taskId) }
    }

    private enum SendResult { case accepted, dropped, retryLater }

    private func sendBatch(_ events: [OnboardingEvent], configVersion: Int) async -> SendResult {
        guard let url = URL(string: AppConfig.apiBaseURL + "/accounts/onboarding/events/") else { return .dropped }
        let batch = OnboardingEventBatch(
            sessionId: sessionId.lowercased(),
            installId: installId,
            configVersion: configVersion,
            appVersion: appVersion,
            locale: Locale.preferredLanguages.first,
            events: events
        )
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Optional: with a token the API links the events to the user.
        if let token = TokenStorage.accessToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        do {
            request.httpBody = try Self.eventEncoder.encode(batch)
            let (_, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 200...299: return .accepted
            case 404, 400, 413, 422: return .dropped   // not live yet, or a batch the API will never take
            default: return .retryLater                 // 401, 429, 5xx: try again later
            }
        } catch {
            return .retryLater                          // offline / timeout
        }
    }

    private static let eventEncoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    private static let timestampFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    // MARK: Tokens (contract §5.3)

    func title(for page: FlowPage) -> String {
        if page.isSubPage { return page.step.subTitle ?? page.step.title }
        return resolve(page.step.title, fallback: page.step.fallbackTitle)
    }

    func body(for page: FlowPage) -> String? {
        if page.isSubPage { return nil }
        guard let body = page.step.body else { return nil }
        return resolve(body, fallback: page.step.fallbackBody)
    }

    /// Fills every token, or uses the fallback for the whole text. Never shows a raw `{…}`.
    private func resolve(_ text: String, fallback: String?) -> String {
        guard let regex = try? Regex(#"\{(answer|sub|sub_plural):([A-Za-z0-9_-]+)\}"#) else { return text }
        var result = text
        for match in text.matches(of: regex) {
            guard let kind = match.output[1].substring.map(String.init),
                  let stepId = match.output[2].substring.map(String.init),
                  let value = tokenValue(kind: kind, stepId: stepId) else {
                return fallback ?? text.replacing(regex, with: "")
            }
            result = result.replacingOccurrences(of: String(text[match.range]), with: value)
        }
        return result
    }

    private func tokenValue(kind: String, stepId: String) -> String? {
        guard let step = steps.first(where: { $0.id == stepId }),
              let option = chosenOption(for: step) else { return nil }
        let sub = chosenSubOption(for: step)
        switch kind {
        case "answer": return option.label
        case "sub": return sub?.labelSingular ?? option.labelSingular
        case "sub_plural": return sub?.labelPlural ?? option.labelPlural
        default: return nil
        }
    }

    // MARK: Template & First Invoice (contract §5.4–5.5)

    private func chosenOption(for step: FlowStep) -> FlowOption? {
        guard let id = answers[step.id]?.first else { return nil }
        return step.options.first { $0.id == id }
    }

    private func chosenSubOption(for step: FlowStep) -> FlowOption? {
        guard let ids = answers[step.id], ids.count > 1, let option = chosenOption(for: step) else { return nil }
        return option.subOptions.first { $0.id == ids[1] }
    }

    /// The template for this user: sub-option's, else option's; the last single-choice step wins.
    var chosenTemplateId: String? {
        var template: String?
        for step in steps where step.kind == .singleChoice {
            guard let option = chosenOption(for: step) else { continue }
            if let id = chosenSubOption(for: step)?.templateId ?? option.templateId { template = id }
        }
        return template
    }

    private var chosenSampleItems: [FlowSampleItem] {
        var items: [FlowSampleItem] = []
        for step in steps where step.kind == .singleChoice {
            guard let option = chosenOption(for: step) else { continue }
            let subItems = chosenSubOption(for: step)?.sampleItems ?? []
            let stepItems = subItems.isEmpty ? option.sampleItems : subItems
            if !stepItems.isEmpty { items = stepItems }
        }
        return Array(items.prefix(10))
    }

    private func savePrefill() {
        let prefill = FirstInvoicePrefill(
            templateId: chosenTemplateId,
            items: chosenSampleItems.map { .init(name: $0.name, quantity: $0.quantity, unitPrice: $0.unitPrice) }
        )
        if let data = try? JSONEncoder().encode(prefill) {
            UserDefaults.standard.set(data, forKey: Self.prefillKey)
        }
    }

    /// The saved prefill for the first invoice, if any. Read once, then cleared.
    func takeFirstInvoicePrefill() -> FirstInvoicePrefill? {
        guard let data = UserDefaults.standard.data(forKey: Self.prefillKey) else { return nil }
        UserDefaults.standard.removeObject(forKey: Self.prefillKey)
        return try? JSONDecoder().decode(FirstInvoicePrefill.self, from: data)
    }

    // MARK: - Link to User (after registration)

    func linkToUser() async {
        do {
            _ = try await APIClient.shared.request(
                OnboardingLinkResponse.self,
                method: "POST",
                path: "/accounts/onboarding/link/",
                body: ["session_id": sessionId, "status": "registered"],
                auth: true
            )
        } catch {
            #if DEBUG
            print("⚠️ [Onboarding] Link failed: \(error)")
            #endif
        }
    }

    // MARK: - Decoding

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    /// Built-in copy of config v1, used when /flow/ gives nothing usable.
    static let builtInFlow: OnboardingFlowResponse = {
        let empty = OnboardingFlowResponse(configVersion: 0, configName: "Built-in", sessionId: nil,
                                           locale: "en", paywallPosition: nil, steps: [])
        guard let data = builtInFlowJSON.data(using: .utf8),
              let flow = try? decoder.decode(OnboardingFlowResponse.self, from: data) else {
            assertionFailure("Built-in onboarding JSON doesn't decode")
            return empty
        }
        return flow
    }()
}

// MARK: - Install ID (Keychain)

private enum InstallID {
    private static let service = "com.invoicor.install"
    private static let account = "install_id"

    static var value: String {
        if let existing = read() { return existing }
        let id = UUID().uuidString.lowercased()
        save(id)
        return id
    }

    private static func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func save(_ value: String) {
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemAdd(attributes as CFDictionary, nil)
    }
}

// MARK: - Built-in Onboarding (config v1 copy)
// Same shape as GET /flow/. Keep in sync with "Onboarding v1" in Django admin
// when it changes a lot; the API version always wins when it's available.

private let builtInFlowJSON = #"""
{
  "config_version": 0,
  "config_name": "Built-in v1",
  "locale": "en",
  "paywall_position": "after_first_invoice",
  "steps": [
    {
      "id": "welcome", "type": "info", "required": true,
      "title": "Professional invoices from your iPhone",
      "body": "Your logo, your style, sent as a PDF your clients take seriously.",
      "cta": "Get started", "template_preview": false
    },
    {
      "id": "business_category", "type": "single_choice", "required": true,
      "title": "What kind of work do you do?", "layout": "grid", "auto_advance": true,
      "sub_title": "Which one fits best?",
      "options": [
        { "id": "trades", "label": "Construction & trades", "icon": "hammer",
          "label_singular": "tradesperson", "label_plural": "tradespeople", "template_id": "classic",
          "sample_items": [
            { "name": "Labour (per hour)", "quantity": "4.00", "unit_price": "45.00" },
            { "name": "Materials", "quantity": "1.00", "unit_price": "120.00" } ],
          "sub_options": [
            { "id": "plumbers-hvac", "label": "Plumber / HVAC", "label_singular": "plumber", "label_plural": "plumbers",
              "sample_items": [
                { "name": "Call-out fee", "quantity": "1.00", "unit_price": "45.00" },
                { "name": "Labour (per hour)", "quantity": "2.00", "unit_price": "55.00" },
                { "name": "Materials", "quantity": "1.00", "unit_price": "85.00" } ] },
            { "id": "electricians", "label": "Electrician", "label_singular": "electrician", "label_plural": "electricians",
              "sample_items": [
                { "name": "Call-out fee", "quantity": "1.00", "unit_price": "45.00" },
                { "name": "Labour (per hour)", "quantity": "3.00", "unit_price": "55.00" },
                { "name": "Electrical materials", "quantity": "1.00", "unit_price": "90.00" } ] },
            { "id": "carpenter", "label": "Carpenter", "label_singular": "carpenter", "label_plural": "carpenters" },
            { "id": "painters", "label": "Painter", "label_singular": "painter", "label_plural": "painters" },
            { "id": "roofers", "label": "Roofer", "label_singular": "roofer", "label_plural": "roofers" },
            { "id": "handyman", "label": "Handyman", "label_singular": "handyman", "label_plural": "handymen" },
            { "id": "general-contractors", "label": "General contractor", "label_singular": "contractor", "label_plural": "contractors" } ] },
        { "id": "home-services", "label": "Cleaning & home", "icon": "house",
          "label_singular": "home service pro", "label_plural": "home service pros", "template_id": "classic",
          "sample_items": [
            { "name": "Cleaning (per hour)", "quantity": "3.00", "unit_price": "30.00" },
            { "name": "Supplies", "quantity": "1.00", "unit_price": "15.00" } ],
          "sub_options": [
            { "id": "cleaning-services", "label": "Cleaning", "label_singular": "cleaner", "label_plural": "cleaners" },
            { "id": "landscaping-lawn-care", "label": "Landscaping & gardening", "label_singular": "gardener", "label_plural": "gardeners" },
            { "id": "window-cleaning", "label": "Window cleaning", "label_singular": "window cleaner", "label_plural": "window cleaners" },
            { "id": "moving", "label": "Moving", "label_singular": "mover", "label_plural": "movers" },
            { "id": "pest-control", "label": "Pest control", "label_singular": "pest control pro", "label_plural": "pest control pros" } ] },
        { "id": "creative", "label": "Creative & media", "icon": "paintpalette",
          "label_singular": "creative", "label_plural": "creatives", "template_id": "classic",
          "sample_items": [
            { "name": "Design work (per hour)", "quantity": "5.00", "unit_price": "60.00" },
            { "name": "Revisions", "quantity": "1.00", "unit_price": "80.00" } ],
          "sub_options": [
            { "id": "freelance-designers", "label": "Graphic / web designer", "label_singular": "designer", "label_plural": "designers" },
            { "id": "photographers-videographers", "label": "Photographer / videographer", "label_singular": "photographer", "label_plural": "photographers" },
            { "id": "writers", "label": "Writer / copywriter", "label_singular": "writer", "label_plural": "writers" },
            { "id": "musicians", "label": "Musician / DJ", "label_singular": "musician", "label_plural": "musicians" } ] },
        { "id": "tech", "label": "Tech & marketing", "icon": "laptopcomputer",
          "label_singular": "tech pro", "label_plural": "tech pros", "template_id": "classic",
          "sample_items": [
            { "name": "Development (per hour)", "quantity": "8.00", "unit_price": "75.00" },
            { "name": "Hosting setup", "quantity": "1.00", "unit_price": "50.00" } ],
          "sub_options": [
            { "id": "web-developers", "label": "Developer", "label_singular": "developer", "label_plural": "developers" },
            { "id": "it-support", "label": "IT support", "label_singular": "IT specialist", "label_plural": "IT specialists" },
            { "id": "social-media-managers", "label": "Marketing / social media", "label_singular": "marketer", "label_plural": "marketers" } ] },
        { "id": "consulting", "label": "Consulting & coaching", "icon": "person.2",
          "label_singular": "consultant", "label_plural": "consultants", "template_id": "classic",
          "sample_items": [
            { "name": "Consulting session", "quantity": "2.00", "unit_price": "90.00" } ],
          "sub_options": [
            { "id": "consultants-coaches", "label": "Consultant / coach", "label_singular": "coach", "label_plural": "coaches" },
            { "id": "tutors", "label": "Tutor / teacher", "label_singular": "tutor", "label_plural": "tutors" },
            { "id": "translators", "label": "Translator", "label_singular": "translator", "label_plural": "translators" } ] },
        { "id": "beauty-wellness", "label": "Beauty & wellness", "icon": "scissors",
          "label_singular": "beauty pro", "label_plural": "beauty pros", "template_id": "classic",
          "sample_items": [
            { "name": "Treatment", "quantity": "1.00", "unit_price": "45.00" },
            { "name": "Products", "quantity": "1.00", "unit_price": "20.00" } ],
          "sub_options": [
            { "id": "hairdressers", "label": "Hairdresser / barber", "label_singular": "hairdresser", "label_plural": "hairdressers" },
            { "id": "beauticians", "label": "Beautician / nails", "label_singular": "beautician", "label_plural": "beauticians" },
            { "id": "personal-trainers", "label": "Personal trainer", "label_singular": "personal trainer", "label_plural": "personal trainers" },
            { "id": "massage-therapists", "label": "Massage therapist", "label_singular": "massage therapist", "label_plural": "massage therapists" },
            { "id": "tattoo-artists", "label": "Tattoo artist", "label_singular": "tattoo artist", "label_plural": "tattoo artists" } ] },
        { "id": "food-events", "label": "Food & events", "icon": "fork.knife",
          "label_singular": "caterer", "label_plural": "caterers", "template_id": "classic",
          "sample_items": [
            { "name": "Catering (per person)", "quantity": "20.00", "unit_price": "25.00" },
            { "name": "Service staff (per hour)", "quantity": "4.00", "unit_price": "30.00" } ],
          "sub_options": [
            { "id": "caterers", "label": "Catering", "label_singular": "caterer", "label_plural": "caterers" },
            { "id": "bakers", "label": "Bakery", "label_singular": "baker", "label_plural": "bakers" },
            { "id": "event-planners", "label": "Event planner", "label_singular": "event planner", "label_plural": "event planners" } ] },
        { "id": "auto-transport", "label": "Auto & transport", "icon": "car",
          "label_singular": "auto pro", "label_plural": "auto pros", "template_id": "classic",
          "sample_items": [
            { "name": "Labour (per hour)", "quantity": "2.00", "unit_price": "60.00" },
            { "name": "Parts", "quantity": "1.00", "unit_price": "75.00" } ],
          "sub_options": [
            { "id": "auto-detailing-mechanics", "label": "Mechanic / auto detailing", "label_singular": "mechanic", "label_plural": "mechanics" },
            { "id": "couriers", "label": "Courier / delivery", "label_singular": "courier", "label_plural": "couriers" },
            { "id": "drivers", "label": "Driver", "label_singular": "driver", "label_plural": "drivers" } ] },
        { "id": "retail", "label": "Shop & products", "icon": "bag",
          "label_singular": "shop owner", "label_plural": "shop owners", "template_id": "classic",
          "sample_items": [
            { "name": "Product", "quantity": "2.00", "unit_price": "25.00" },
            { "name": "Shipping", "quantity": "1.00", "unit_price": "6.95" } ],
          "sub_options": [
            { "id": "shop", "label": "Shop", "label_singular": "shop owner", "label_plural": "shop owners" },
            { "id": "webshop", "label": "Webshop", "label_singular": "webshop owner", "label_plural": "webshop owners" },
            { "id": "wholesale", "label": "Wholesale", "label_singular": "wholesaler", "label_plural": "wholesalers" } ] },
        { "id": "other", "label": "Something else", "icon": "ellipsis", "template_id": "classic",
          "sample_items": [
            { "name": "Service", "quantity": "1.00", "unit_price": "100.00" },
            { "name": "Hours worked", "quantity": "2.00", "unit_price": "40.00" } ] }
      ]
    },
    {
      "id": "invoice_volume", "type": "single_choice", "required": true,
      "title": "How many invoices do you send per month?", "layout": "list", "auto_advance": true,
      "options": [
        { "id": "1-5", "label": "1–5" },
        { "id": "6-20", "label": "6–20" },
        { "id": "21-50", "label": "21–50" },
        { "id": "50-plus", "label": "More than 50" },
        { "id": "just-starting", "label": "Just starting out" }
      ]
    },
    {
      "id": "main_goal", "type": "multi_choice", "required": false,
      "title": "What matters most to you?", "body": "Choose up to 2.", "cta": "Continue", "layout": "list",
      "min_selections": 1, "max_selections": 2,
      "options": [
        { "id": "paid_faster", "label": "Getting paid faster", "icon": "banknote" },
        { "id": "look_professional", "label": "Looking professional", "icon": "sparkles" },
        { "id": "save_time", "label": "Saving time", "icon": "clock" },
        { "id": "track_payments", "label": "Keeping track of who paid", "icon": "checklist" }
      ]
    },
    {
      "id": "heard_about", "type": "single_choice", "required": false,
      "title": "How did you hear about Invoicor?", "layout": "list", "shuffle_options": true, "auto_advance": true,
      "options": [
        { "id": "instagram", "label": "Instagram" },
        { "id": "facebook", "label": "Facebook" },
        { "id": "tiktok", "label": "TikTok" },
        { "id": "youtube", "label": "YouTube" },
        { "id": "google", "label": "Google search" },
        { "id": "app_store", "label": "App Store" },
        { "id": "accountant", "label": "My accountant or bookkeeper" },
        { "id": "friend", "label": "A friend or colleague" },
        { "id": "article", "label": "An article or blog" },
        { "id": "other", "label": "Something else" }
      ]
    },
    {
      "id": "personal_result", "type": "info", "required": true,
      "title": "Your {sub:business_category} invoice is ready",
      "body": "We set up a template with example items for {sub_plural:business_category}. Make it yours: change anything you like.",
      "cta": "Create my account", "template_preview": true,
      "fallback_title": "Your invoice template is ready",
      "fallback_body": "We set up a template with example items. Make it yours: change anything you like."
    }
  ]
}
"""#
