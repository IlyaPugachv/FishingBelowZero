import Foundation
import SwiftUI
import UIKit

nonisolated struct ArrivalPayload: Sendable {
    let archive: LakeArchive

    static func prepare(resetInvalid: Bool) throws -> ArrivalPayload {
        let archive = try LakeArchive.prepare(resetInvalid: resetInvalid)
        try LakeArtwork.checkFiles(in: archive.catalog)
        return ArrivalPayload(archive: archive)
    }

    @MainActor static func read(resetInvalid: Bool = false) async -> Result<ArrivalPayload, LakeFailure> {
        let operation = Task.detached(priority: .userInitiated) {
            try ArrivalPayload.prepare(resetInvalid: resetInvalid)
        }
        do {
            let payload = try await withTaskCancellationHandler {
                try await operation.value
            } onCancel: {
                operation.cancel()
            }
            let catalog = payload.archive.catalog
            for key in catalog.interfaceArt + catalog.buttonArt {
                guard UIImage(named: key) != nil else { return .failure(.noScenes) }
            }
            return .success(payload)
        } catch let failure as LakeFailure {
            return .failure(failure)
        } catch {
            return .failure(.noScenes)
        }
    }

    @MainActor func present(in game: LakeGame) {
        LakeImageCache.install(archive.catalog.atlasOrder)
        game.enter(archive)
    }
}

struct ArrivalView: View {
    @Environment(LakeGame.self) private var game
    @State private var response: Result<ArrivalPayload, LakeFailure>?
    @State private var elapsed: TimeInterval = 0
    @State private var exitTime: TimeInterval = 3.8

    var body: some View {
        LoadingArt(elapsed: elapsed, gentle: game.gentle, ready: response != nil)
            .ignoresSafeArea()
            .task {
                _ = game.prepareArrival()
                let next = await ArrivalPayload.read()
                if !Task.isCancelled && response == nil {
                    exitTime = min(5.99, max(3.8, elapsed + 0.45))
                    response = next
                }
            }
            .task(id: game.active) {
                guard game.active else { return }
                let offset = elapsed
                let zero = ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled && game.active {
                    let seconds = offset + ProcessInfo.processInfo.systemUptime - zero
                    elapsed = min(seconds, 5.99)
                    if response == nil && seconds >= 5.99 {
                        response = .failure(.late)
                    }
                    if let response {
                        let minimum: TimeInterval
                        switch response {
                        case .success: minimum = exitTime
                        case .failure: minimum = 2.51
                        }
                        if seconds >= minimum {
                            let destination = await game.prepareArrival().value
                            guard !Task.isCancelled, game.active else { return }
                            game.finishArrival(response, offer: destination)
                            return
                        }
                    }
                    do {
                        try await Task.sleep(for: .milliseconds(game.gentle ? 30 : 16))
                    } catch { return }
                }
            }
    }
}

struct ArrivalRecovery: View {
    @Environment(LakeGame.self) private var game
    let problem: LakeFailure
    @State private var reading = false
    @State private var attempts = 0
    @State private var confirmingReset = false
    @State private var resetInvalid = false

    var body: some View {
        ZStack {
            PolarBackdrop()
            GeometryReader { area in
                ScrollView {
                    VStack(spacing: 18) {
                        Image("iceMark")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 84)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .accessibilityHidden(true)
                        Text(problem.message)
                            .multilineTextAlignment(.center)
                            .lakeHeading(.title2)
                            .accessibilityAddTraits(.isHeader)
                        if problem == .badProgress {
                            Text("Your journal has not been changed.")
                                .foregroundStyle(Color.frost)
                                .font(.body)
                        }
                        Button {
                            guard !reading else { return }
                            game.cue(.tap)
                            resetInvalid = false
                            reading = true
                            attempts += 1
                        } label: {
                            HStack(spacing: 10) {
                                if reading {
                                    ProgressView()
                                        .tint(Color.deepIce)
                                }
                                Text(reading ? "Opening…" : "Try Again")
                                    .font(.lake(.headline, weight: .heavy))
                            }
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(LinearGradient.catchGold, in: RoundedRectangle(cornerRadius: 16))
                            .foregroundStyle(Color.deepIce)
                        }
                        .buttonStyle(LakePressStyle())
                        .disabled(reading)
                        .padding(.top, 8)
                        if problem == .badProgress {
                            Button("Reset Progress", role: .destructive) {
                                game.cue(.warning)
                                confirmingReset = true
                            }
                            .font(.lake(.body))
                            .foregroundStyle(Color.salmon)
                            .frame(minHeight: 44)
                            .disabled(reading)
                            .buttonStyle(LakePressStyle())
                        }
                    }
                    .padding(28)
                    .frame(minHeight: area.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .alert("Reset progress?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) { game.cue(.tap) }
            Button("Reset Progress", role: .destructive) {
                game.cue(.tap)
                resetInvalid = true
                reading = true
                attempts += 1
            }
        } message: {
            Text("This replaces the unreadable journal and clears all attempts, records, postcards and badges. This cannot be undone.")
        }
        .task(id: attempts) {
            guard attempts > 0 else { return }
            let response = await ArrivalPayload.read(resetInvalid: resetInvalid)
            guard !Task.isCancelled else { return }
            reading = false
            switch response {
            case .success(let payload):
                game.retrySucceeded(payload)
            case .failure(let reason):
                game.launchFailure(reason)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: reading)
    }
}
