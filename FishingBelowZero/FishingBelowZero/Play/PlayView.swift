import SwiftUI
import UIKit

struct PlayView: View {
    @Environment(LakeGame.self) private var game
    let location: LakeLocation
    let task: LakeTask
    @State private var ending: LakeAttempt?

    var body: some View {
        if let attempt = game.record(task.id).attempt ?? ending {
            SearchSession(location: location, task: task, initial: attempt) { completed in
                ending = completed
                game.finish(completed)
            }
            .id(attempt.id)
        }
    }
}

private struct SearchSession: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.scenePhase) private var phase
    let location: LakeLocation
    let task: LakeTask
    let finish: (LakeAttempt) -> Void

    @State private var scene: SearchScene
    @State private var attempt: LakeAttempt
    @State private var layout: SearchFieldLayout
    @State private var gestureSource: SearchViewport?
    @State private var moved = false
    @State private var pulse: SearchPulse?
    @State private var lastMissSound: TimeInterval = -.infinity
    @State private var opening = true
    @State private var ready = false
    @State private var leaving = false
    @State private var restarting = false
    @State private var finishing = false
    @State private var answerInB = false
    @State private var sendingLoop = false
    @State private var movementEnd: ContinuousClock.Instant?
    @State private var coveredAttempt: LakeAttempt?
    @State private var switching = false
    @State private var shutter = 0.0
    @State private var switchID = 0

    init(
        location: LakeLocation,
        task: LakeTask,
        initial: LakeAttempt,
        finish: @escaping (LakeAttempt) -> Void
    ) {
        self.location = location
        self.task = task
        self.finish = finish
        self._scene = State(initialValue: SearchScene(task: task))
        self._attempt = State(initialValue: initial)
        self._layout = State(initialValue: SearchFieldLayout(space: .zero, paired: task.mode != .memory))
    }

    private var memory: Bool { task.mode == .memory }
    private var lantern: Bool { task.mode == .lantern }

    private var canInteract: Bool {
        ready && !leaving && !restarting && !finishing && !game.busy && phase == .active
            && game.failure == nil && game.currentRoute == .play(task.id)
    }

    private var victorySaved: Bool {
        finishing && game.lastResult?.taskID == task.id && game.record(task.id).attempt == nil
    }

    private var toolsAvailable: Bool {
        canInteract && !switching && layout.size.width > 0
    }

    private var canSearch: Bool {
        toolsAvailable && movementEnd == nil
    }

    private var viewport: SearchViewport {
        SearchViewport(size: layout.size, attempt: attempt)
    }

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                SearchHeader(
                    location: location,
                    task: task,
                    count: attempt.found.count,
                    compact: proxy.size.width < 390 || proxy.size.height < 705,
                    perform: handle
                )
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
                .opacity(opening ? 0 : 1)
                .layoutPriority(1)

                if memory {
                    memoryIntro
                        .layoutPriority(1)
                }
                field
                    .padding(.horizontal, 12)
                if memory || lantern {
                    SearchModeSwitch(
                        memory: memory,
                        second: memory ? attempt.searching : attempt.panMode,
                        secondAvailable: memory || attempt.zoom > 1,
                        perform: handle
                    )
                    .padding(.horizontal, 16)
                    .opacity(opening ? 0 : 1)
                    .layoutPriority(1)
                }
                SearchToolRail(
                    zoom: attempt.zoom,
                    hints: attempt.hints,
                    activeHint: attempt.activeHint != nil,
                    perform: handle
                )
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .disabled(!toolsAvailable)
                .opacity(opening ? 0 : 1)
                .layoutPriority(1)
            }
            .padding(.vertical, 4)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .disabled(!canInteract)
        }
        .overlayPreferenceValue(FindAnchorKey.self) { anchors in
            if sendingLoop, !game.gentle,
               let source = anchors[answerInB ? .lower : .upper],
               let destination = anchors[.counter] {
                GeometryReader { proxy in
                    ClosingLoop(start: proxy[source], finish: proxy[destination])
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .task(id: switchID) { [switchID] in
            guard memory, switching else { return }
            await revealPicture(request: switchID)
        }
        .task(id: victorySaved) {
            guard victorySaved, !game.gentle else { return }
            do {
                try await Task.sleep(for: .milliseconds(260))
            } catch {
                return
            }
            guard phase == .active, !leaving else { return }
            sendingLoop = true
        }
        .task { await reveal() }
        .task(id: movementEnd) {
            guard let end = movementEnd else { return }
            try? await Task.sleep(until: end, clock: .continuous)
            guard !Task.isCancelled, movementEnd == end else { return }
            movementEnd = nil
        }
        .onDisappear {
            leaving = true
            endGesture()
        }
        .onChange(of: phase) { _, value in
            if value != .active {
                endGesture()
                pulse = nil
            }
        }
        .onChange(of: game.busy) { _, value in
            if value {
                endGesture()
            }
        }
        .alert("Restart this task?", isPresented: $restarting) {
            Button("Cancel", role: .cancel) {
                game.cue(.tap)
            }
            Button("Restart", role: .destructive) {
                guard !game.busy, !finishing else { return }
                game.cue(.tap)
                game.restart(task.id)
            }
        } message: {
            Text("Your current finds and hints will be cleared. Your best result stays.")
        }
    }

    private var memoryIntro: some View {
        VStack(spacing: 5) {
            Text(attempt.searching ? "Search" : "Study")
                .lakeHeading(.title2, gold: true)
                .contentTransition(.opacity)
            Text(attempt.searching ? "Tap the three changes." : "Look closely. You can return anytime.")
                .font(.lake(.subheadline, weight: .semibold))
                .foregroundStyle(Color.frost)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
                .frame(minHeight: 40, alignment: .top)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .opacity(opening ? 0 : 1)
        .animation(.easeInOut(duration: 0.15), value: attempt.searching)
    }

    private var field: some View {
        GeometryReader { proxy in
            let arrangement = SearchFieldLayout(space: proxy.size, paired: !memory)
            let current = coveredAttempt ?? attempt
            let camera = SearchViewport(size: arrangement.size, attempt: current)
            ZStack {
                VStack(spacing: SearchFieldLayout.spacing) {
                    pane(attempt: current, camera: camera, variantB: memory && current.searching)
                    if !memory {
                        pane(attempt: current, camera: camera, variantB: true)
                            .offset(y: opening && !game.gentle ? 12 : 0)
                    }
                }
                .opacity(opening ? 0 : 1)

                SceneContactSurface(layout: arrangement, enabled: canSearch, action: contact)
                    .accessibilityHidden(true)

                if let pulse, let message = pulse.message {
                    SearchNotice(message: message, gentle: game.gentle)
                        .id(pulse.id)
                }
            }
            .frame(width: arrangement.size.width, height: arrangement.height)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            .onChange(of: arrangement, initial: true) { _, next in
                endGesture()
                layout = next
            }
        }
    }

    private func pane(attempt displayed: LakeAttempt, camera: SearchViewport, variantB: Bool) -> some View {
        ComparisonPicture(
            location: location,
            task: task,
            scene: scene,
            attempt: displayed,
            camera: camera,
            variantB: variantB,
            pulse: coveredAttempt == nil ? pulse : nil,
            gentle: game.gentle,
            shutter: shutter
        ) { command in
            guard canSearch else { return }
            game.dismissMira()
            switch command {
            case .inspect(let point):
                inspect(point, lower: variantB && !memory)
            case .illuminate(let point):
                guard lantern else { return }
                let illuminated = viewport.illuminating(point)
                attempt.panMode = false
                applyView(illuminated)
                announce("Light moved.")
            }
        }
    }

    private func reveal() async {
        leaving = false
        if opening {
            let duration = game.gentle ? 0.12 : 0.28
            withAnimation(.easeOut(duration: duration)) { opening = false }
            try? await Task.sleep(for: .seconds(duration))
        }
        guard !Task.isCancelled else { return }
        ready = true
    }

    private func handle(_ action: SearchAction) {
        guard canInteract else { return }
        game.dismissMira()
        endGesture()
        switch action {
        case .back:
            game.cue(.tap)
            game.back(from: .play(task.id))
        case .zoomBy(let step):
            guard toolsAvailable else { return }
            zoom(to: attempt.zoom + step)
        case .resetView:
            guard toolsAvailable else { return }
            zoom(to: 1)
        case .adjustView(let step):
            guard toolsAvailable else { return }
            let camera = viewport
            let target = CGPoint(
                x: camera.midpoint.x + camera.size.width * step.width,
                y: camera.midpoint.y + camera.size.height * step.height
            )
            let next = camera.panning(from: camera.midpoint, to: target)
            if next != camera {
                applyView(next)
            }
        case .hint:
            guard toolsAvailable else { return }
            requestHint()
        case .restart:
            guard toolsAvailable else { return }
            game.cue(.warning)
            restarting = true
        case .selectSegment(let second):
            selectMode(second: second)
        }
    }

    private func zoom(to next: CGFloat) {
        let camera = viewport
        let adjusted = camera.scaling(to: next, anchor: camera.midpoint, movingTo: camera.midpoint)
        if camera.zoom == adjusted.zoom {
            game.cue(.tap)
            return
        }
        game.cue(.select)
        applyView(adjusted)
    }

    private func applyView(_ target: SearchViewport, duration: Double = 0.19) {
        if game.gentle || viewport == target {
            attempt.updateViewport(target, lantern: lantern)
        } else {
            movementEnd = .now.advanced(by: .seconds(duration))
            withAnimation(.smooth(duration: duration)) {
                attempt.updateViewport(target, lantern: lantern)
            }
        }
        game.save(attempt)
    }

    private func selectMode(second: Bool) {
        if memory {
            guard second != attempt.searching else { return }
            game.cue(.select)
            pulse = nil
            var next = attempt
            next.searching = second
            switchPicture(to: next)
        } else if lantern {
            guard second != attempt.panMode, !second || attempt.zoom > 1 else { return }
            game.cue(.select)
            pulse = nil
            attempt.panMode = second
            game.save(attempt)
        }
    }

    private func switchPicture(to next: LakeAttempt) {
        if coveredAttempt == nil {
            coveredAttempt = attempt
            switching = true
            switchID += 1
        }
        attempt = next
        game.save(next)
    }

    private func revealPicture(request: Int) async {
        guard request == switchID else { return }
        let duration = game.gentle ? 0.1 : 0.085
        withAnimation(.easeIn(duration: duration)) { shutter = 1 }
        try? await Task.sleep(for: .seconds(duration))
        guard !Task.isCancelled, request == switchID else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            coveredAttempt = nil
        }
        withAnimation(.easeOut(duration: duration)) { shutter = 0 }
        try? await Task.sleep(for: .seconds(duration))
        guard !Task.isCancelled, request == switchID else { return }
        switching = false
    }

    private func requestHint() {
        guard let item = scene.nextHint(for: attempt) else { return }
        let target = viewport.focusing(on: item, light: lantern)
        let isNew = !attempt.hinted.contains(item.id)
        let cue: LakeCue = isNew ? .hint : .tap
        game.cue(cue)
        pulse = SearchPulse(.hint(item.id))
        if memory && !attempt.searching {
            var next = attempt
            next.searching = true
            next.hinted.insert(item.id)
            next.activeHint = item.id
            next.updateViewport(target, lantern: false)
            switchPicture(to: next)
        } else {
            attempt.hinted.insert(item.id)
            attempt.activeHint = item.id
            attempt.panMode = false
            applyView(target, duration: 0.3)
        }
        let index = scene.readingOrder.firstIndex(where: { $0.id == item.id }) ?? 0
        let usage = attempt.hints == 1 ? "1 hint used" : "\(attempt.hints) hints used"
        announce("Hint. Look in area \(index + 1). \(usage).")
    }

    private func contact(_ event: SceneContact) {
        switch event {
        case .start:
            guard canSearch else { return }
            game.dismissMira()
            gestureSource = viewport
            moved = false
        case .beginPinch:
            guard canSearch, gestureSource != nil else { return }
            gestureSource = viewport
        case .pinch(let anchor, let midpoint, let factor):
            guard canSearch, let source = gestureSource else { return }
            let next = source.scaling(
                to: source.zoom * factor,
                anchor: anchor,
                movingTo: midpoint
            )
            followFinger(next)
        case .drag(let origin, let current):
            guard canSearch, let source = gestureSource else { return }
            if lantern && !attempt.panMode {
                followFinger(source.illuminating(current))
            } else if source.zoom > 1 {
                followFinger(source.panning(from: origin, to: current))
            }
        case .tap(let point, let lower):
            guard canSearch, gestureSource != nil else { return }
            inspect(point, lower: lower)
        case .finish:
            endGesture()
        }
    }

    private func followFinger(_ target: SearchViewport) {
        guard target != viewport else { return }
        moved = true
        attempt.updateViewport(target, lantern: lantern)
    }

    private func endGesture() {
        gestureSource = nil
        guard moved, !finishing else { return }
        moved = false
        game.save(attempt)
    }

    private func inspect(_ point: CGPoint, lower: Bool) {
        let camera = viewport
        if memory && !attempt.searching {
            explain(.study)
            return
        }
        if lantern && !camera.isLit(point) {
            explain(.beyondLight)
            return
        }
        guard let id = scene.hit(at: point, in: camera) else {
            let time = ProcessInfo.processInfo.systemUptime
            pulse = SearchPulse(.miss(camera.unproject(point), lower: lower))
            if time - lastMissSound >= 0.25 {
                game.cue(.miss)
                lastMissSound = time
            }
            announce("No change here.")
            return
        }
        guard attempt.found.insert(id).inserted else {
            game.cue(.soft)
            pulse = SearchPulse(.repeatTouch(id))
            announce("Already found.")
            return
        }
        if attempt.activeHint == id {
            attempt.activeHint = nil
        }
        pulse = SearchPulse(.found(id))
        let count = attempt.found.count
        announce("Difference found. \(count) of \(task.total).")
        if count == task.total {
            finishing = true
            answerInB = lower || memory
            game.dismissMira()
            finish(attempt)
        } else {
            game.cue(.find)
            game.save(attempt)
        }
    }

    private func explain(_ event: SearchPulse.Event) {
        game.cue(.soft)
        let notice = SearchPulse(event)
        pulse = notice
        if let message = notice.message {
            announce(message)
        }
    }

    private func announce(_ text: String) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}

private struct SearchNotice: View {
    let message: String
    let gentle: Bool
    @State private var showing = false

    var body: some View {
        Text(message)
            .font(.lake(.subheadline))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(Color.snow)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient.lakeGlass)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.catchGold, lineWidth: 1)
            }
            .padding(.horizontal, 14)
            .offset(y: showing || gentle ? 0 : 6)
            .opacity(showing ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                withAnimation(.easeOut(duration: 0.15)) {
                    showing = true
                }
                do {
                    try await Task.sleep(for: .milliseconds(1500))
                } catch {
                    return
                }
                withAnimation(.easeIn(duration: 0.16)) {
                    showing = false
                }
            }
    }
}
