import SwiftUI
import UIKit

struct PracticeBoard: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase
    let page: Int
    let coached: Bool
    @State private var exercise: LakeAttempt
    @State private var layout: SearchFieldLayout
    @State private var source: SearchViewport?
    @State private var pulse: SearchPulse?
    @State private var lastMiss: TimeInterval = -.infinity
    @State private var moving = false
    @State private var generation = 0
    @State private var curtain = 0.0
    @State private var concealing = false
    @State private var showingB = false

    init(page: Int, coached: Bool = false) {
        self.page = page
        self.coached = coached
        let lesson = PracticeLesson(number: page)
        self._exercise = State(initialValue: Self.start(lesson))
        self._layout = State(initialValue: SearchFieldLayout(space: .zero, paired: lesson != .memory))
    }

    private static func start(_ lesson: PracticeLesson) -> LakeAttempt {
        var exercise = LakeAttempt(taskID: "practice")
        if lesson == .lantern {
            exercise.beam = PracticeObject.leftFish.center
        }
        return exercise
    }

    private var lesson: PracticeLesson { PracticeLesson(number: page) }
    private var memory: Bool { lesson == .memory }
    private var found: Bool { exercise.found.contains(PracticeObject.fishKey) }
    private var camera: SearchViewport { SearchViewport(size: layout.size, attempt: exercise) }
    private var toolsAvailable: Bool { phase == .active && layout.size.width > 0 }
    private var ready: Bool { !moving && toolsAvailable }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let field = SearchFieldLayout(space: proxy.size, paired: !memory)
                let view = SearchViewport(size: field.size, attempt: exercise)
                ZStack {
                    VStack(spacing: SearchFieldLayout.spacing) {
                        picture(in: view, variantB: memory && showingB)
                        if !memory {
                            picture(in: view, variantB: true)
                                .transition(.opacity)
                        }
                    }
                    contactSurface(field)
                        .accessibilityHidden(true)
                        .id(page)
                    if let pulse, let message = pulse.message {
                        PracticeNotice(text: message, gentle: game.gentle)
                            .id(pulse.id)
                    }
                }
                .frame(width: field.size.width, height: field.height)
                .position(x: proxy.size.width * 0.5, y: proxy.size.height * 0.5)
                .onChange(of: field, initial: true) { _, next in
                    source = nil
                    layout = next
                }
            }

            controls
                .frame(minHeight: 44)
                .layoutPriority(1)
                .id(page)
                .transition(.opacity)
        }
        .onChange(of: page) { _, _ in
            generation += 1
            source = nil
            pulse = nil
            concealing = false
            moving = false
            showingB = false
            curtain = 0
            let change: Animation? = game.gentle ? nil : .smooth(duration: 0.24)
            withAnimation(change) {
                exercise = Self.start(lesson)
            }
        }
        .onChange(of: phase) { _, phase in
            if phase != .active {
                source = nil
                pulse = nil
            }
        }
    }

    @ViewBuilder private func contactSurface(_ field: SearchFieldLayout) -> some View {
        if !coached && (lesson == .lantern || lesson == .zoom) {
            PracticeScrollCapture(layout: field, enabled: ready, action: contact)
        } else {
            SceneContactSurface(layout: field, enabled: ready, action: contact)
        }
    }

    private func picture(in view: SearchViewport, variantB: Bool) -> some View {
        PracticePair(
            lesson: lesson,
            coached: coached,
            variantB: variantB,
            camera: view,
            found: found,
            highlighted: exercise.activeHint != nil,
            pulse: pulse,
            shutter: curtain
        ) { command in
            guard ready else { return }
            game.dismissMira()
            switch command {
            case .inspect(let point):
                inspect(point, lower: variantB && !memory)
            case .illuminate(let point):
                exercise.updateViewport(camera.illuminating(point), lantern: true)
                announce("Light moved.")
            }
        }
    }

    @ViewBuilder private var controls: some View {
        switch lesson {
        case .zoom:
            PracticeZoom(zoom: exercise.zoom, change: zoom, pan: pan)
                .disabled(!toolsAvailable)
                .modifier(PracticeTarget(active: coached))
        case .hint:
            let activeHint = exercise.activeHint != nil
            Button(action: hint) {
                HStack(spacing: 9) {
                    LakeSymbol("btnHint", size: 23, onGold: activeHint)
                    Text(found ? "Try Hint Again" : "Hint \(exercise.hints)")
                        .font(.lake(.headline, weight: .heavy).monospacedDigit())
                        .foregroundStyle(activeHint ? Color.deepIce : Color.catchGold)
                        .contentTransition(game.gentle ? .opacity : .numericText())
                        .animation(.easeOut(duration: 0.18), value: exercise.hints)
                    if found {
                        Image(systemName: "checkmark")
                            .foregroundStyle(Color.aurora)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 22)
                .frame(minHeight: 44)
                .background { SearchRailPlate(hint: true, active: activeHint) }
                .animation(.easeInOut(duration: 0.18), value: activeHint)
                .contentShape(Rectangle())
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .buttonStyle(LakePressStyle())
            .accessibilityLabel(found ? "Try Hint Again" : "Hint")
            .accessibilityValue(found ? "Marked" : "\(exercise.hints) used")
            .modifier(PracticeTarget(active: coached))
        case .memory:
            SearchModeSwitch(
                memory: true,
                second: exercise.searching,
                secondAvailable: true
            ) { choice in
                if case .selectSegment(let search) = choice {
                    selectPicture(search)
                }
            }
            .modifier(PracticeTarget(active: coached))
        case .compare, .lantern:
            ZStack {
                if found {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .accessibilityHidden(true)
                        Text("Marked in both pictures.")
                            .multilineTextAlignment(.center)
                    }
                    .font(.lake(.subheadline))
                    .foregroundStyle(Color.aurora)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .transition(game.gentle ? .opacity : .offset(y: 5).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .animation(.easeOut(duration: 0.17), value: found)
        }
    }

    private func contact(_ event: SceneContact) {
        guard ready else { return }
        switch event {
        case .start:
            game.dismissMira()
            source = camera
        case .beginPinch:
            guard source != nil else { return }
            source = camera
        case .pinch(let anchor, let midpoint, let factor):
            guard lesson == .zoom, let source else { return }
            let target = source.scaling(to: source.zoom * factor, anchor: anchor, movingTo: midpoint)
            exercise.updateViewport(target, lantern: false)
        case .drag(let origin, let current):
            guard let source else { return }
            if lesson == .lantern {
                exercise.updateViewport(source.illuminating(current), lantern: true)
            } else if lesson == .zoom && source.zoom > 1 {
                exercise.updateViewport(source.panning(from: origin, to: current), lantern: false)
            }
        case .tap(let point, let lower):
            guard source != nil else { return }
            inspect(point, lower: lower)
        case .finish:
            source = nil
        }
    }

    private func pan(_ step: CGSize) {
        guard toolsAvailable, exercise.zoom > 1 else { return }
        game.dismissMira()
        let current = camera
        let destination = CGPoint(
            x: current.midpoint.x + current.size.width * step.width,
            y: current.midpoint.y + current.size.height * step.height
        )
        let next = current.panning(from: current.midpoint, to: destination)
        if next != current { move(to: next) }
    }

    private func zoom(_ amount: CGFloat) {
        guard toolsAvailable else { return }
        game.dismissMira()
        let current = camera
        let target = current.scaling(to: amount, anchor: current.midpoint, movingTo: current.midpoint)
        guard target.zoom != current.zoom else {
            game.cue(.tap)
            return
        }
        game.cue(.select)
        move(to: target)
    }

    private func move(to target: SearchViewport) {
        guard !game.gentle else {
            exercise.updateViewport(target, lantern: false)
            return
        }
        moving = true
        generation += 1
        let active = generation
        withAnimation(.smooth(duration: 0.19)) {
            exercise.updateViewport(target, lantern: false)
        } completion: {
            if generation == active {
                moving = false
            }
        }
    }

    private func hint() {
        guard ready else { return }
        game.dismissMira()
        if found {
            withAnimation(.easeOut(duration: 0.15)) {
                exercise = Self.start(.hint)
            }
        }
        let addition = exercise.hinted.insert(PracticeObject.fishKey).inserted
        exercise.activeHint = PracticeObject.fishKey
        game.cue(addition ? .hint : .tap)
        pulse = SearchPulse(.hint(PracticeObject.fishKey))
        announce("Hint. Look for the red fish on the right, below the crate.")
    }

    private func inspect(_ point: CGPoint, lower: Bool) {
        if memory && !exercise.searching {
            explain(.study)
            return
        }
        if lesson == .lantern && !camera.isLit(point) {
            explain(.beyondLight)
            return
        }
        guard PracticeObject.rightFish.contains(point, in: camera) else {
            pulse = SearchPulse(.miss(camera.unproject(point), lower: lower))
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastMiss >= 0.25 {
                game.cue(.miss)
                lastMiss = now
            }
            announce("No change here.")
            return
        }
        guard exercise.found.insert(PracticeObject.fishKey).inserted else {
            pulse = SearchPulse(.repeatTouch(PracticeObject.fishKey))
            game.cue(.soft)
            announce("Already marked.")
            return
        }
        exercise.activeHint = nil
        pulse = SearchPulse(.found(PracticeObject.fishKey))
        game.cue(.find)
        announce(memory ? "Difference found." : "Marked in both pictures.")
    }

    private func selectPicture(_ search: Bool) {
        game.dismissMira()
        guard search != exercise.searching else { return }
        game.cue(.select)
        exercise.searching = search
        pulse = nil
        source = nil
        guard !concealing else { return }
        generation += 1
        let active = generation
        let duration = game.gentle ? 0.1 : 0.085
        moving = true
        concealing = true
        withAnimation(.easeIn(duration: duration), completionCriteria: .removed) {
            curtain = 1
        } completion: {
            guard generation == active else { return }
            concealing = false
            var swap = Transaction()
            swap.disablesAnimations = true
            withTransaction(swap) {
                showingB = exercise.searching
            }
            withAnimation(.easeOut(duration: duration), completionCriteria: .removed) {
                curtain = 0
            } completion: {
                if generation == active {
                    moving = false
                }
            }
        }
    }

    private func explain(_ event: SearchPulse.Event) {
        let prompt = SearchPulse(event)
        pulse = prompt
        game.cue(.soft)
        if let message = prompt.message {
            announce(message)
        }
    }

    private func announce(_ text: String) {
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }
}

private struct PracticeTarget: ViewModifier {
    let active: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if active {
            content.miraTarget("practice")
        } else {
            content
        }
    }
}

private struct PracticeZoom: View {
    let zoom: CGFloat
    let change: (CGFloat) -> Void
    let pan: (CGSize) -> Void

    private var factor: String {
        Double(zoom).formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US")))
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                change(zoom - 0.5)
            } label: {
                control("minus")
            }
            .accessibilityLabel("Zoom out")
            .disabled(zoom <= 1)

            Button {
                change(1)
            } label: {
                VStack(spacing: 1) {
                    Text("\(factor)×")
                        .font(.lake(.headline, weight: .heavy).monospacedDigit())
                        .foregroundStyle(Color.snow)
                    Text("Reset View")
                        .font(.lake(.caption, weight: .semibold))
                        .foregroundStyle(Color.frost)
                }
                .frame(minWidth: 90, minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Reset View")
            .accessibilityValue("\(factor) times")
            .picturePanActions(zoom: zoom, move: pan)

            Button {
                change(zoom + 0.5)
            } label: {
                control("plus")
            }
            .accessibilityLabel("Zoom in")
            .disabled(zoom >= 3)
        }
        .buttonStyle(LakePressStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 5)
        .background { SearchRailPlate() }
    }

    private func control(_ icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 17, weight: .heavy, design: .rounded))
            .foregroundStyle(Color.iceBlue)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

private struct PracticeNotice: View {
    let text: String
    let gentle: Bool
    @State private var shown = false

    var body: some View {
        Text(text)
            .multilineTextAlignment(.center)
            .font(.lake(.subheadline))
            .foregroundStyle(Color.snow)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                shape.fill(LinearGradient.lakeGlass)
                shape.strokeBorder(Color.catchGold, lineWidth: 1)
            }
            .padding(.horizontal, 15)
            .opacity(shown ? 1 : 0)
            .offset(y: gentle || shown ? 0 : 6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                withAnimation(.easeOut(duration: 0.13)) {
                    shown = true
                }
                do {
                    try await Task.sleep(for: .milliseconds(1500))
                } catch {
                    return
                }
                withAnimation(.easeOut(duration: 0.16)) {
                    shown = false
                }
            }
    }
}

private struct PracticeScrollCapture: UIViewRepresentable {
    let layout: SearchFieldLayout
    let enabled: Bool
    let action: (SceneContact) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PictureTouchView {
        let field = PictureTouchView()
        field.isMultipleTouchEnabled = true
        field.isExclusiveTouch = true
        field.isOpaque = false
        field.backgroundColor = .clear
        field.accessibilityElementsHidden = true
        let capture = UIPanGestureRecognizer()
        capture.cancelsTouchesInView = false
        capture.delaysTouchesBegan = false
        capture.delaysTouchesEnded = false
        capture.delegate = context.coordinator
        field.addGestureRecognizer(capture)
        return field
    }

    func updateUIView(_ uiView: PictureTouchView, context: Context) {
        uiView.configure(layout: layout, enabled: enabled, receive: action)
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard let scroll = otherGestureRecognizer.view as? UIScrollView,
                  scroll.panGestureRecognizer === otherGestureRecognizer,
                  let field = gestureRecognizer.view else { return false }
            return field.isDescendant(of: scroll)
        }
    }
}
