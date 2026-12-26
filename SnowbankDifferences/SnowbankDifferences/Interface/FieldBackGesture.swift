import SwiftUI
import UIKit

struct FieldBackGesture: UIViewControllerRepresentable {
    let game: LakeGame
    let route: LakeRoute

    func makeUIViewController(context: Context) -> EdgeController {
        let controller = EdgeController()
        controller.game = game
        controller.route = route
        return controller
    }

    func updateUIViewController(_ controller: EdgeController, context: Context) {
        controller.game = game
        controller.route = route
    }

    static func dismantleUIViewController(_ controller: EdgeController, coordinator: ()) {
        controller.releaseRecognizer()
    }

    final class EdgeController: UIViewController, UIGestureRecognizerDelegate {
        weak var game: LakeGame?
        var route: LakeRoute?
        private weak var recognizer: UIGestureRecognizer?
        private weak var previous: UIGestureRecognizerDelegate?
        private var wasEnabled = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let edge = navigationController?.interactivePopGestureRecognizer,
                  edge.delegate !== self else { return }
            previous = edge.delegate
            wasEnabled = edge.isEnabled
            recognizer = edge
            edge.delegate = self
            edge.isEnabled = true
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            releaseRecognizer()
        }

        func releaseRecognizer() {
            if let recognizer, recognizer.delegate === self {
                recognizer.delegate = previous
                recognizer.isEnabled = wasEnabled
            }
            recognizer = nil
            previous = nil
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let navigationController,
                  navigationController.viewControllers.count > 1,
                  navigationController.transitionCoordinator == nil,
                  navigationController.presentedViewController == nil,
                  let game, game.currentRoute == route,
                  game.active, !game.busy, game.failure == nil else { return false }
            if case .tutorial = route, game.replayPage > 1 { return false }
            return route != .finale
        }
    }
}
