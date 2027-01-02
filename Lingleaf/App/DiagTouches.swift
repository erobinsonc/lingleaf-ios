// Temporary diagnosis, never merged: does a touch reach the app, which view gets it, and does the link open?
import UIKit

enum Diag {
    static func log(_ text: String) {
        let line = "\(Date.now.timeIntervalSince1970) \(text)\n"
        let url = URL(fileURLWithPath: "/tmp/lingleaf-diag.log")
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }

    @MainActor static func start() {
        guard let old = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.sendEvent(_:))),
              let new = class_getInstanceMethod(UIApplication.self, #selector(UIApplication.diagSendEvent(_:))) else { return }
        method_exchangeImplementations(old, new)
        log("LAUNCH")
    }
}

extension UIApplication {
    @objc dynamic func diagSendEvent(_ event: UIEvent) {
        for touch in event.allTouches ?? [] where touch.phase != .stationary {
            let place = touch.location(in: nil)
            Diag.log("TOUCH before phase=\(touch.phase.rawValue) at=\(place) view=\(touch.view.map { String(describing: type(of: $0)) } ?? "nil")")
        }
        diagSendEvent(event)
        for touch in event.allTouches ?? [] where touch.phase != .stationary {
            let gestures = (touch.gestureRecognizers ?? []).map { "\(type(of: $0)):\($0.state.rawValue)" }.joined(separator: ",")
            var scroll = touch.view
            while let view = scroll, !(view is UIScrollView) { scroll = view.superview }
            let moving = (scroll as? UIScrollView).map {
                "offset=\($0.contentOffset) dragging=\($0.isDragging) decelerating=\($0.isDecelerating) tracking=\($0.isTracking)"
            } ?? "no scroll view"
            Diag.log("TOUCH after phase=\(touch.phase.rawValue) view=\(touch.view.map { String(describing: type(of: $0)) } ?? "nil") \(moving) gestures=\(gestures)")
        }
    }
}
