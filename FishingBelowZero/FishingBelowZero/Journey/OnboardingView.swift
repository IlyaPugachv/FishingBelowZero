import SwiftUI
import Foundation
import UIKit
import AppTrackingTransparency
import AdSupport

enum PracticeLesson: Int, CaseIterable {
    case compare = 1
    case zoom
    case hint
    case lantern
    case memory

    init(number: Int) {
        self = PracticeLesson(rawValue: number) ?? .compare
    }

    var title: String {
        switch self {
        case .compare: "Find the missing fish"
        case .zoom: "Move both views"
        case .hint: "Try a hint"
        case .lantern: "Follow the light"
        case .memory: "Remember the scene"
        }
    }

    var instruction: String {
        switch self {
        case .compare: "Tap the extra red fish or the empty spot in the other picture."
        case .zoom: "Pinch to zoom. Drag to move both pictures together."
        case .hint: "A hint shows where to look. Tap the spot yourself."
        case .lantern: "Move the light across both pictures. Tap inside the beam."
        case .memory: "Study the picture, then switch to Search. Go back as often as you like."
        }
    }
}

struct OnboardingView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var copyHeight: CGFloat = 110
    @AccessibilityFocusState private var readingTitle: Bool
    @GestureState private var readingFurther = false
    @State private var advancing = true
    @State private var replayStarted = false
    @State private var changing = false
    @State private var exiting = false
    let replay: Bool

    private var page: Int {
        replay ? (replayStarted ? game.replayPage : 1) : game.introPage
    }

    private var lesson: PracticeLesson {
        PracticeLesson(number: page)
    }

    private var canReturn: Bool {
        page > 1 || replay
    }

    private var pageDuration: Double { game.gentle ? 0.13 : 0.24 }

    private var stepTransition: AnyTransition {
        guard !game.gentle else { return .opacity }
        let delta: CGFloat = advancing ? 16 : -16
        return .asymmetric(
            insertion: .offset(x: delta).combined(with: .opacity),
            removal: .offset(x: -delta).combined(with: .opacity)
        )
    }

    var body: some View {
        GeometryReader { proxy in
            let inset: CGFloat = proxy.size.width <= 375 ? 16 : 20
            let compact = proxy.size.height <= 680
            let reserved = min(
                max(68, proxy.size.height - 470),
                typeSize.isAccessibilitySize ? proxy.size.height * 0.34 : copyHeight
            )
            VStack(spacing: 0) {
                navigation
                    .padding(.horizontal, inset)
                LessonProgress(position: page, gentle: game.gentle)
                    .padding(.horizontal, inset)
                    .padding(.top, 6)
                    .padding(.bottom, compact ? 12 : 20)
                instructions
                    .frame(height: reserved, alignment: .top)
                    .padding(.horizontal, inset)
                PracticeBoard(page: page, coached: true)
                    .padding(.horizontal, inset)
                    .allowsHitTesting(!changing)
                LakeAction(lesson == .memory ? (replay ? "Done" : "Start") : "Next") {
                    advance()
                }
                .contentTransition(.opacity)
                .disabled(changing)
                .padding(.horizontal, inset)
                .padding(.top, compact ? 8 : 16)
                .padding(.bottom, compact ? 6 : 12)
            }
            .padding(.top, 4)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .disabled(exiting)
        }
        .onAppear {
            if replay && !replayStarted {
                game.replayPage = 1
                replayStarted = true
            }
            game.scheduleMira()
        }
        .onChange(of: page) { _, _ in
            game.scheduleMira()
        }
        .task(id: page) {
            guard changing else { return }
            try? await Task.sleep(for: .seconds(pageDuration))
            guard !Task.isCancelled else { return }
            changing = false
            readingTitle = true
        }
        .accessibilityAction(.escape) {
            if canReturn {
                goBack()
            }
        }
    }

    private var navigation: some View {
        HStack(spacing: 6) {
            if canReturn {
                Button(action: goBack) {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.subheadline.weight(.semibold))
                            .accessibilityHidden(true)
                        Text("Back")
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .disabled(changing)
                .transition(.opacity)
            } else {
                Color.clear
                    .frame(width: 56, height: 44)
                    .accessibilityHidden(true)
            }

            Spacer(minLength: 0)

            GuideButton()
            Button {
                guard !exiting else { return }
                game.cue(.tap)
                leave()
            } label: {
                Text("Skip")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .overlay {
            Text("\(page) of \(PracticeLesson.allCases.count)")
                .font(.lake(.subheadline).monospacedDigit())
                .foregroundStyle(Color.catchGold)
                .contentTransition(game.gentle ? .opacity : .numericText(countsDown: !advancing))
                .accessibilityLabel("Page \(page) of \(PracticeLesson.allCases.count)")
                .allowsHitTesting(false)
        }
        .lineLimit(1)
        .font(.lake(.body))
        .foregroundStyle(Color.snow)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .buttonStyle(LakePressStyle())
    }

    private var instructions: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 6) {
                Text(lesson.title)
                    .lakeHeading(.title)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($readingTitle)
                Text(lesson.instruction)
                    .font(.body)
                    .foregroundStyle(Color.frost)
                    .lineSpacing(1.5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 5)
        }
        .scrollBounceBehavior(.basedOnSize)
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .updating($readingFurther) { _, state, _ in state = true }
        )
        .onChange(of: readingFurther) { _, scrolling in
            if scrolling { game.dismissMira() }
        }
        .id(page)
        .transition(stepTransition)
    }

    private func advance() {
        guard !changing, !exiting else { return }
        if lesson == .memory {
            leave()
        } else {
            change(to: page + 1)
        }
    }

    private func goBack() {
        guard !changing, !exiting, canReturn else { return }
        game.cue(.tap)
        if page > 1 {
            change(to: page - 1)
        } else {
            leave()
        }
    }

    private func change(to number: Int) {
        game.dismissMira()
        advancing = number > page
        changing = true
        let move: Animation = game.gentle ? .easeInOut(duration: pageDuration) : .smooth(duration: pageDuration)
        withAnimation(move) {
            if replay {
                game.replayPage = number
            } else {
                game.introPage = number
            }
        }
    }

    private func leave() {
        guard !exiting else { return }
        exiting = true
        game.completeIntroduction()
    }
}

private struct LessonProgress: View {
    let position: Int
    let gentle: Bool

    var body: some View {
        HStack(spacing: 5) {
            ForEach(PracticeLesson.allCases, id: \.rawValue) { item in
                GeometryReader { slot in
                    let current = item.rawValue == position
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.frost.opacity(0.22))
                        Capsule()
                            .fill(current ? Color.catchGold : Color.aurora)
                            .frame(width: gentle || item.rawValue <= position ? slot.size.width : 0)
                            .opacity(item.rawValue <= position ? 1 : 0)
                    }
                }
            }
        }
        .frame(height: 3)
        .animation(.easeInOut(duration: gentle ? 0.13 : 0.22), value: position)
        .accessibilityHidden(true)
    }
}

extension CatchAttribution {
    private static var pendingConsent: Task<Bool, Never>?

    static var allowed: Bool {
        ATTrackingManager.trackingAuthorizationStatus == .authorized
    }

    static func askForConsent(until deadline: ContinuousClock.Instant) async -> Bool {
        if let pendingConsent { return await pendingConsent.value }
        let task = Task<Bool, Never> {
            do { return try await resolveConsent(until: deadline) } catch { return false }
        }
        pendingConsent = task
        return await task.value
    }

    private static func resolveConsent(until deadline: ContinuousClock.Instant) async throws -> Bool {
        if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            guard let reason = Bundle.main.object(forInfoDictionaryKey: "NSUserTrackingUsageDescription") as? String,
                  !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        }
        let clock = ContinuousClock()
        while ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            guard clock.now < deadline else { return false }
            guard UIApplication.shared.applicationState == .active else {
                try await Task.sleep(for: .milliseconds(250))
                continue
            }
            try await Task.sleep(for: .milliseconds(600))
            guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { break }
            guard clock.now < deadline else { return false }
            guard UIApplication.shared.applicationState == .active else { continue }
            _ = await ATTrackingManager.requestTrackingAuthorization()
        }
        for _ in 0..<20 {
            guard allowed, advertisingID == nil else { break }
            try await Task.sleep(for: .milliseconds(150))
        }
        return true
    }

    private static var advertisingID: String? {
        guard allowed else { return nil }
        let value = ASIdentifierManager.shared().advertisingIdentifier.uuidString
        return value == "00000000-0000-0000-0000-000000000000" ? nil : value
    }

    static var deviceID: String {
        return advertisingID ?? UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
    }
}
