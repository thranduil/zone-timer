import AppKit
import SwiftUI

@main
enum ZoneTimerApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = MenuBarTimer()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

@MainActor
final class MenuBarTimer: NSObject, NSApplicationDelegate, NSPopoverDelegate, ObservableObject {
    private static let presetKey = "selectedPresetMinutes"

    private let clock = ContinuousClock()
    private let statusItem = NSStatusBar.system.statusItem(withLength: 56)
    private let popover = NSPopover()
    private let quitMenu = NSMenu()
    private let chime = NSSound(named: NSSound.Name("Glass"))
    @Published private(set) var countdown = Countdown(
        preset: Preset(rawValue: UserDefaults.standard.integer(forKey: presetKey)) ?? .thirty
    )
    private var tick: Timer?
    private var displayedReading: Countdown.Reading?
    private var popoverKeyMonitor: Any?
    private var displayAsleep = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        chime?.volume = 0.35
        popover.behavior = .transient
        popover.delegate = self
        let quit = quitMenu.addItem(
            withTitle: "Quit Zone Timer",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quit.target = NSApp
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusButtonClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.setAccessibilityLabel("Zone Timer")
            button.toolTip = "Zone Timer. Right-click for Quit."
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(didWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(screensDidSleep(_:)),
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(screensDidWake(_:)),
            name: NSWorkspace.screensDidWakeNotification,
            object: nil
        )
        refresh()
    }

    @objc private func statusButtonClicked(_ button: NSStatusBarButton) {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp || (event.type == .leftMouseUp && event.modifierFlags.contains(.control)) {
            if popover.isShown {
                popover.performClose(button)
            }
            let bottom = button.isFlipped ? button.bounds.maxY : button.bounds.minY
            quitMenu.popUp(positioning: nil, at: NSPoint(x: button.bounds.minX, y: bottom), in: button)
            return
        }

        if popover.isShown {
            popover.performClose(button)
            return
        }

        popover.contentViewController = NSHostingController(rootView: TimerMenu(timer: self))
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard let window = popover.contentViewController?.view.window else { return }
        window.makeKey()
        popoverKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak window] event in
            guard let self, let window, event.window === window else { return event }
            return self.quitMenu.performKeyEquivalent(with: event) ? nil : event
        }
        button.state = .on
    }

    func popoverDidClose(_ notification: Notification) {
        if let popoverKeyMonitor {
            NSEvent.removeMonitor(popoverKeyMonitor)
            self.popoverKeyMonitor = nil
        }
        statusItem.button?.state = .off
        popover.contentViewController = nil
    }

    func toggle() {
        let previousState = countdown.state
        let now = clock.now
        let wallDate = Date.now
        countdown.toggle(at: now, wallDate: wallDate)
        refresh(at: now, wallDate: wallDate)

        switch previousState {
        case .ready, .finished:
            popover.performClose(nil)
        case .running, .paused:
            break
        }
    }

    func selectPreset(_ preset: Preset) {
        countdown.select(preset)
        UserDefaults.standard.set(preset.rawValue, forKey: Self.presetKey)
        refresh()
    }

    @objc private func didWake(_ notification: Notification) {
        refresh()
    }

    @objc private func screensDidSleep(_ notification: Notification) {
        displayAsleep = true
        refresh()
    }

    @objc private func screensDidWake(_ notification: Notification) {
        displayAsleep = false
        refresh()
    }

    @objc private func tickDidFire(_ timer: Timer) {
        refresh()
    }

    private func refresh() {
        refresh(at: clock.now, wallDate: .now)
    }

    private func refresh(at now: ContinuousClock.Instant, wallDate: Date) {
        tick?.invalidate()
        tick = nil
        var advanced = countdown
        let didFinish = advanced.advance(at: now)
        if advanced.state != countdown.state {
            countdown = advanced
        }
        if didFinish {
            chime?.play()
        }

        let reading = countdown.reading(
            at: now,
            wallDate: wallDate,
            reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            displayAsleep: displayAsleep
        )
        if reading.seconds != displayedReading?.seconds
            || reading.doneRevealStep != displayedReading?.doneRevealStep {
            statusItem.button?.image = PixelDigits.image(for: reading)
            displayedReading = reading
        }
        let stateDescription = countdown.state.accessibilityDescription
        let accessibilityValue = reading.isFinished
            ? stateDescription
            : "\(reading.accessibilityDescription). \(stateDescription)."
        statusItem.button?.setAccessibilityValue(accessibilityValue)
        guard let delay = reading.nextTickDelay else { return }
        let timer = Timer(
            timeInterval: delay,
            target: self,
            selector: #selector(tickDidFire(_:)),
            userInfo: nil,
            repeats: false
        )
        timer.tolerance = reading.isFinished ? 0 : 0.02
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.add(timer, forMode: .eventTracking)
        tick = timer
    }
}
