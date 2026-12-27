import SwiftUI

struct HelpView: View {
    @Environment(LakeGame.self) private var game
    @State private var section: PracticeLesson? = .compare

    var body: some View {
        VStack(spacing: 0) {
            LakeHeader("How to Play")
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        introduction
                        ForEach(PracticeLesson.allCases, id: \.self) { lesson in
                            lessonRow(lesson, reader: reader)
                                .id(lesson)
                        }
                        FieldSeparator()
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 12)
                }
                .dismissGuideOnScroll(game)
                .scrollBounceBehavior(.basedOnSize)
            }
            LakeAction("Replay Tutorial", primary: false) {
                game.open(.tutorial)
            }
            .miraTarget("lesson")
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Find six differences")
                .font(.system(.title2, design: .serif, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text("Compare each pair by day or by night. Find all six changes to finish your visit.")
            Text("No timer. Missed taps won’t end your attempt.")
                .foregroundStyle(Color.frost)
            Text("Your best result is the fewest hints you used.")
                .foregroundStyle(Color.frost)
        }
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 12)
        .padding(.bottom, 22)
    }

    private func lessonRow(_ lesson: PracticeLesson, reader: ScrollViewProxy) -> some View {
        let open = section == lesson
        return VStack(alignment: .leading, spacing: 0) {
            FieldSeparator()
            Button {
                game.cue(.select)
                game.dismissMira()
                let transition: Animation = game.gentle ? .easeOut(duration: 0.13) : .snappy(duration: 0.22)
                withAnimation(transition) {
                    section = open ? nil : lesson
                } completion: {
                    if section == lesson {
                        withAnimation(game.gentle ? nil : .smooth(duration: 0.22)) {
                            reader.scrollTo(lesson, anchor: .top)
                        }
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    lesson.helpSymbol
                        .frame(width: 26)
                        .accessibilityHidden(true)
                    Text(lesson.helpTitle)
                        .font(.headline)
                        .foregroundStyle(open ? Color.copper : Color.snow)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .foregroundStyle(Color.frost)
                        .font(.subheadline.weight(.medium))
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 14)
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(LakePressStyle())
            .accessibilityValue(open ? "Expanded" : "Collapsed")
            VStack(alignment: .leading, spacing: 0) {
                if open {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(lesson.helpInstruction)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Practice here. This won’t change your progress.")
                            .font(.subheadline)
                            .foregroundStyle(Color.frost)
                            .fixedSize(horizontal: false, vertical: true)
                        PracticeBoard(page: lesson.rawValue)
                            .frame(height: lesson == .memory ? 324 : 370)
                            .id(lesson.rawValue)
                    }
                    .padding(.bottom, 14)
                    .transition(.opacity)
                }
            }
            .clipped()
        }
    }
}

private extension PracticeLesson {
    var helpTitle: String {
        switch self {
        case .compare: "Compare"
        case .zoom: "Zoom and move"
        case .hint: "Hints"
        case .lantern: "Lantern Hunt"
        case .memory: "Frozen Memory"
        }
    }

    var helpInstruction: String {
        switch self {
        case .compare:
            "Tap a changed object in either picture. If it’s missing, the empty spot works too. Each find is marked in both pictures."
        case .zoom:
            "Pinch or use − and + to zoom up to 3×. Drag to move both pictures together. Tap the scale to reset the view."
        case .hint:
            "Hint points to a change. Tap the spot yourself to mark it. Until you find it, Hint takes you back to the same place at no extra cost."
        case .lantern:
            "Finish Night to unlock both challenges. Move the beam over the two pictures and find three changes. Tap inside the bright circle. When zoomed in, use Light to aim or Pan to move the pictures."
        case .memory:
            "Study the scene, then switch to Search to find three changes. Only Search accepts answers. Switch back to Study whenever you like."
        }
    }

    @ViewBuilder var helpSymbol: some View {
        switch self {
        case .compare:
            Image(systemName: "rectangle.on.rectangle")
                .foregroundStyle(Color.copper)
        case .zoom:
            Image(systemName: "plus.magnifyingglass")
                .foregroundStyle(Color.copper)
        case .hint:
            LakeSymbol("btnHint")
        case .lantern:
            LakeSymbol("btnLantern")
        case .memory:
            LakeSymbol("btnMemory")
        }
    }
}
