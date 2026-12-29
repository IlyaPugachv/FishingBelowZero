import SwiftUI
import Accessibility
import UIKit

struct ContentView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var orientations: UIInterfaceOrientationMask {
        switch game.arrival {
        case .offer: .all
        case .fieldGuide: .allButUpsideDown
        default: .portrait
        }
    }

    var body: some View {
        ZStack {
            Color.deepIce.ignoresSafeArea()
            landing
                .allowsHitTesting(!game.busy && game.failure == nil)
                .accessibilityHidden(game.failure != nil)
                .animation(.easeInOut(duration: game.gentle ? 0.13 : 0.32), value: game.arrival)
            if game.preparing {
                FieldSpinner()
                    .transition(.opacity)
            }
            if let message = game.notice {
                FieldNotice(message: message)
                    .transition(.opacity)
            }
            if let problem = game.failure {
                SaveRecovery(problem: problem)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: game.failure)
        .animation(.easeOut(duration: 0.2), value: game.notice)
        .animation(.easeOut(duration: 0.12), value: game.preparing)
        .statusBarHidden()
        .onChange(of: orientations, initial: true) { _, value in
            FishingAppDelegate.setOrientations(value)
        }
        .onChange(of: reduceMotion, initial: true) { _, value in
            game.motionLimited = value
        }
        .onChange(of: phase, initial: true) { _, value in
            game.sceneActivity(value == .active)
        }
    }

    @ViewBuilder private var landing: some View {
        @Bindable var game = game
        switch game.arrival {
        case .loading:
            ArrivalView()
        case .offer(let url):
            ZStack {
                Color.black.ignoresSafeArea()
                LakeOfferBrowser(destination: url) {
                    game.initialOfferFailed(url)
                }
            }
            .preferredColorScheme(.light)
        case .fieldGuide:
            LakeFieldGuide(onExit: game.leaveFieldGuide)
        case .recovery(let problem):
            ArrivalRecovery(problem: problem)
        case .welcome:
            FieldPage(route: nil) {
                OnboardingView(replay: false)
            }
        case .home:
            NavigationStack(path: $game.path) {
                FieldPage(route: nil) {
                    HomeView()
                }
                .navigationDestination(for: LakeRoute.self) { route in
                    FieldPage(route: route) {
                        destination(route)
                    }
                }
            }
        }
    }

    @ViewBuilder private func destination(_ route: LakeRoute) -> some View {
        switch route {
        case .map:
            LakeMapView()
        case .location(let key):
            if let stop = game.location(key) {
                LocationView(location: stop)
            }
        case .play(let key):
            if let stop = game.location(key), let task = game.task(key) {
                PlayView(location: stop, task: task)
            }
        case .settings:
            SettingsView()
        case .progress:
            LakeProgressView()
        case .journal:
            JournalView()
        case .postcard(let key):
            if let stop = game.location(key) {
                PostcardView(location: stop)
            }
        case .help:
            HelpView()
        case .tutorial:
            OnboardingView(replay: true)
        case .finale:
            FinaleView()
        case .results:
            if let result = game.lastResult,
               let stop = game.location(result.taskID),
               let task = game.task(result.taskID) {
                ResultsView(location: stop, task: task, result: result)
            }
        }
    }
}

private struct FieldPage<Content: View>: View {
    @Environment(LakeGame.self) private var game
    let route: LakeRoute?
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            PolarBackdrop()
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if let route, route != .finale {
                FieldBackGesture(game: game, route: route)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .overlayPreferenceValue(MiraAnchors.self) { anchors in
            if game.currentRoute == route, let tip = game.tip {
                MiraOverlay(tip: tip, anchors: anchors)
                    .id(tip.key + tip.target)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.18), value: game.tip)
    }
}

private struct FieldSpinner: View {
    @State private var visible = false

    var body: some View {
        ProgressView("Opening scene…")
            .font(.lake(.callout))
            .tint(Color.catchGold)
            .foregroundStyle(Color.snow)
            .padding(22)
            .background(LinearGradient.lakeGlass, in: RoundedRectangle(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Color.iceBlue.opacity(0.55)) }
            .opacity(visible ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(210))
                if !Task.isCancelled {
                    withAnimation(.easeOut(duration: 0.14)) { visible = true }
                }
            }
    }
}

private struct FieldNotice: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.lake(.callout))
            .foregroundStyle(Color.aurora)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(Color.lakePanel, in: Capsule())
            .overlay {
                Capsule().strokeBorder(Color.aurora.opacity(0.55), lineWidth: 1)
            }
            .padding(.top, 56)
            .frame(maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}

private struct SaveRecovery: View {
    @Environment(LakeGame.self) private var game
    let problem: LakeFailure
    @State private var confirming = false
    @AccessibilityFocusState private var focus: Bool

    private var canCancel: Bool {
        problem == .reset || problem == .image
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.64).ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                panel
                ScrollView { panel }
            }
            .background(LinearGradient.lakeGlass, in: RoundedRectangle(cornerRadius: 26))
            .overlay {
                RoundedRectangle(cornerRadius: 26)
                    .strokeBorder(Color.catchGold.opacity(0.72))
            }
            .padding(22)
        }
        .accessibilityAddTraits(.isModal)
        .onAppear { focus = true }
        .animation(.easeInOut(duration: 0.15), value: confirming)
    }

    private var panel: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title)
                .foregroundStyle(Color.catchGold)
                .accessibilityHidden(true)
            Text(confirming ? "Unsaved changes may be lost." : problem.message)
                .foregroundStyle(Color.snow)
                .multilineTextAlignment(.center)
                .font(.lake(.title3))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused($focus)
                .padding(.bottom, 6)
            if confirming {
                LakeAction("Stay") { confirming = false }
                LakeAction("Leave", primary: false) { game.discardWrite() }
            } else {
                LakeAction("Try Again") { game.retry() }
                LakeAction(canCancel ? "Cancel" : "Leave", primary: false) {
                    if canCancel {
                        game.discardWrite()
                    } else {
                        confirming = true
                    }
                }
            }
        }
        .padding(22)
    }
}
