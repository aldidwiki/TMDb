#if DEBUG
import SwiftUI
import UIKit

struct NetworkLogPresentation: ViewModifier {
    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .background {
                NetworkLogShakeListener(enabled: !isPresented) {
                    isPresented = true
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .sheet(isPresented: $isPresented) {
                NetworkLogView(store: .shared)
                    .preferredColorScheme(.light)
                    .presentationDetents([.large])
            }
    }
}

private struct NetworkLogShakeListener: UIViewControllerRepresentable {
    let enabled: Bool
    let onShake: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.enabled = enabled
        controller.onShake = onShake
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onShake = onShake
        guard controller.enabled != enabled else { return }
        controller.enabled = enabled
        if enabled {
            DispatchQueue.main.async { controller.listenIfVisible() }
        } else {
            controller.resignFirstResponder()
        }
    }

    final class Controller: UIViewController {
        var enabled = true
        var onShake: (() -> Void)?
        override var canBecomeFirstResponder: Bool { enabled }

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
            NotificationCenter.default.addObserver(
                self, selector: #selector(listenIfVisible),
                name: UIResponder.keyboardDidHideNotification, object: nil
            )
            NotificationCenter.default.addObserver(
                self, selector: #selector(listenIfVisible),
                name: UIApplication.didBecomeActiveNotification, object: nil
            )
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            listenIfVisible()
        }

        @objc func listenIfVisible() {
            guard enabled, viewIfLoaded?.window?.isKeyWindow == true else { return }
            becomeFirstResponder()
        }

        override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
            guard enabled, motion == .motionShake else {
                super.motionEnded(motion, with: event)
                return
            }
            onShake?()
        }
    }
}
#endif
