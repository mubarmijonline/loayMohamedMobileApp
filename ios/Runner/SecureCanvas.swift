import UIKit

// MARK: - Screen shield: no screenshots, no recordings (owner, 2026-12-11)
//
// iOS has no switch for this. What it does have: the layer a secure text
// field draws into (`UITextField.isSecureTextEntry`) is left out of
// screenshots, screen recordings and mirroring. Draw the app inside that
// layer and captures come out black, while the screen looks normal.
//
// The first attempt (removed earlier) crashed at launch, because it did
//
//     window.layer.superlayer?.addSublayer(field.layer)   // superlayer is nil
//     field.layer.sublayers?.first?.addSublayer(window.layer)
//
// putting the window's layer inside its own descendant: a cycle. This one
// never moves the window. It adds the field to the window, then moves the
// app's own view (Flutter's root view) into the field's secure layer:
//
//     window.layer
//       field.layer               (a subview of the window, full size)
//         secure canvas layer
//           flutterView.layer     (moved here; the view stays the window's)
//
// The window is never inside itself. The field takes no touches, so taps
// still reach the app (hit testing follows views, not layers). It is
// installed once the window is on screen, not during launch.
//
// Private behaviour: if a future iOS changes the field's layers, the shield
// is simply not installed (logged, `isActive` false) and the app runs as
// before, with recording detection still pausing video.
final class ScreenShield {
    private var field: UITextField?

    var isActive: Bool { field != nil }

    func install(in window: UIWindow) {
        guard field == nil, let content = window.rootViewController?.view else { return }
        let secure = UITextField(frame: window.bounds)
        secure.isSecureTextEntry = true
        secure.isUserInteractionEnabled = false
        secure.backgroundColor = .clear
        secure.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.addSubview(secure)
        secure.layoutIfNeeded()
        // The secure canvas: the field's own content layer. iOS 17+ keeps it
        // last, earlier versions first.
        let layers = secure.layer.sublayers ?? []
        guard let canvas = (ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 17, minorVersion: 0, patchVersion: 0))
            ? layers.last : layers.first) else {
            NSLog("ScreenShield: no secure layer found, not installed")
            secure.removeFromSuperview()
            return
        }
        canvas.frame = window.bounds
        canvas.addSublayer(content.layer)
        field = secure
        NSLog("ScreenShield: installed")
    }

    /// The canvas follows the window when it changes size (rotation, iPad
    /// split view).
    func layout(in window: UIWindow) {
        guard let secure = field else { return }
        secure.frame = window.bounds
        let layers = secure.layer.sublayers ?? []
        for layer in layers where layer.sublayers?.contains(where: {
            $0 === window.rootViewController?.view.layer
        }) == true {
            layer.frame = window.bounds
        }
    }
}

/// Opaque cover shown over the window while the app is backgrounded.
///
/// Without this the OS snapshots whatever is on screen for the multitasking
/// card — which, in a video app, is a frame of the lesson. `FLAG_SECURE` gives
/// Android this for free; iOS needs it done by hand.
///
/// Unlike the removed canvas, this only *adds* a subview and removes it again.
/// It never re-parents anything.
final class AppSwitcherCover {

    private var cover: UIView?

    /// Whether the cover is currently installed.
    var isShowing: Bool { cover != nil }

    func show(in window: UIWindow) {
        guard cover == nil else { return }
        let view = UIView(frame: window.bounds)
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // The launch screen's navy (LaunchBackground: the website's hero navy,
        // with its dark-mode shade) so the card reads as the app, not a crash.
        view.backgroundColor = UIColor(named: "LaunchBackground") ?? UIColor(
            red: 0x16 / 255.0, green: 0x39 / 255.0, blue: 0x63 / 255.0, alpha: 1
        )

        // The website's mark (BrandMark). "AppIcon" cannot be loaded by name,
        // which is why this used to fall back to the old launch artwork.
        if let icon = UIImage(named: "BrandMark") {
            let imageView = UIImageView(image: icon)
            imageView.contentMode = .scaleAspectFit
            imageView.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(imageView)
            NSLayoutConstraint.activate([
                imageView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                imageView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                imageView.widthAnchor.constraint(equalToConstant: 120),
                imageView.heightAnchor.constraint(equalToConstant: 120),
            ])
        }

        window.addSubview(view)
        window.bringSubviewToFront(view)
        cover = view
    }

    func hide() {
        cover?.removeFromSuperview()
        cover = nil
    }
}
