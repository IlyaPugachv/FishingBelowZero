import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var systemGentle
    @State private var confirmingReset = false
    @State private var showingFieldGuide = false

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("Settings", route: .settings)
            FieldScroll {
                VStack(alignment: .leading, spacing: 24) {
                    controls
                    reset
                    VStack(alignment: .leading, spacing: 6) {
                        FieldSeparator()
                        FieldRowLink(title: "How to Play", system: "book.closed") {
                            guard !showingFieldGuide, !confirmingReset else { return }
                            game.open(.help, from: .settings)
                        }
                        FieldSeparator()
                        FieldRowLink(title: "Field Guide", system: "globe") {
                            guard game.currentRoute == .settings, !showingFieldGuide, !confirmingReset else { return }
                            game.dismissMira()
                            showingFieldGuide = true
                        }
                        FieldSeparator()
                        if let policy = LakePublications.privacyPolicyURL {
                            FieldRowLink(title: "Privacy Policy", system: "hand.raised") {
                                guard game.currentRoute == .settings, !showingFieldGuide, !confirmingReset else { return }
                                game.dismissMira()
                                openURL(policy)
                            }
                            .accessibilityHint("Opens in your browser.")
                            FieldSeparator()
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .fullScreenCover(isPresented: $showingFieldGuide) {
            LakePageView(page: .fieldGuide, fromSettings: true) {
                showingFieldGuide = false
            }
            .statusBarHidden()
            .onAppear { FishingAppDelegate.setOrientations(.allButUpsideDown) }
            .onDisappear { FishingAppDelegate.setOrientations(.portrait) }
        }
        .alert("Reset progress?", isPresented: $confirmingReset) {
            Button("Cancel", role: .cancel) { game.cue(.tap) }
            Button("Reset Progress", role: .destructive) {
                game.cue(.tap)
                game.resetProgress()
            }
        } message: {
            Text("This clears all attempts, records, postcards and badges. Your settings and tutorial stay.")
        }
    }

    private var controls: some View {
        @Bindable var model = game
        return VStack(spacing: 0) {
            InstrumentSwitch(
                title: "Sound",
                detail: "Play effects and ambient sounds.",
                onSymbol: "speaker.wave.2.fill",
                offSymbol: "speaker.slash",
                value: $model.sound
            )
            FieldSeparator()
            InstrumentSwitch(
                title: "Haptics",
                detail: "Feel taps and discoveries.",
                onSymbol: "iphone.radiowaves.left.and.right",
                offSymbol: "iphone",
                value: $model.haptics
            )
            FieldSeparator()
            InstrumentSwitch(
                title: "Guide",
                detail: "Show tips from Mira.",
                onSymbol: "lightbulb.fill",
                offSymbol: "lightbulb",
                value: $model.guide
            )
            .fieldTarget("guide")
            FieldSeparator()
            InstrumentSwitch(
                title: "Reduce Motion",
                detail: systemGentle ? "On in iOS Settings" : "Use gentler transitions.",
                onSymbol: "figure.stand",
                offSymbol: "wind",
                value: systemGentle ? .constant(true) : $model.reduceMotion
            )
            .disabled(systemGentle)
        }
        .padding(.horizontal, 14)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient.lakeGlass)
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.iceBlue.opacity(0.43))
                }
        }
    }

    private var reset: some View {
        Button {
            guard game.currentRoute == .settings, !showingFieldGuide, !confirmingReset else { return }
            game.dismissMira()
            game.cue(.warning)
            confirmingReset = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.counterclockwise")
                    .accessibilityHidden(true)
                Text("Reset Progress")
                    .font(.lake(.body))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(minHeight: 50)
            .foregroundStyle(Color.salmon)
            .contentShape(Rectangle())
        }
        .buttonStyle(LakePressStyle())
        .disabled(game.busy)
        .accessibilityHint("Review what will be cleared before resetting.")
    }
}

private struct InstrumentSwitch: View {
    @Environment(LakeGame.self) private var game
    @Environment(\.dynamicTypeSize) private var type
    let title: String
    let detail: String
    let onSymbol: String
    let offSymbol: String
    @Binding var value: Bool

    var body: some View {
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Button {
                withAnimation(game.gentle ? .easeOut(duration: 0.14) : .smooth(duration: 0.19)) {
                    value.toggle()
                }
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: value ? onSymbol : offSymbol)
                        .font(.body.weight(.medium))
                        .frame(width: 24, height: 24)
                        .foregroundStyle(value ? Color.catchGold : Color.frost)
                        .contentTransition(.opacity)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.lake(.headline))
                            .foregroundStyle(Color.snow)
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Color.frost)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(LakePressStyle())
            Toggle(title, isOn: $value)
                .labelsHidden()
                .tint(Color.switchOn)
                .frame(minWidth: 52, minHeight: 44)
        }
        .padding(.vertical, 13)
        .onChange(of: value) { _, _ in game.dismissMira() }
        .accessibilityRepresentation {
            Toggle(title, isOn: $value)
                .accessibilityHint(detail)
        }
    }
}
