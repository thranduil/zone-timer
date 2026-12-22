import Foundation

enum Preset: Int, CaseIterable {
    case five = 5
    case fifteen = 15
    case thirty = 30
    case fortyFive = 45
    case sixty = 60
    case nextHour = -1

    static let fixedDurations = allCases.filter { $0 != .nextHour }

    func duration(from date: Date, calendar: Calendar) -> Duration {
        guard self == .nextHour else { return .seconds(rawValue * 60) }
        let nextHour = calendar.nextDate(
            after: date,
            matching: DateComponents(minute: 0, second: 0),
            matchingPolicy: .strict
        )
        return .seconds(nextHour?.timeIntervalSince(date) ?? 3600)
    }
}

struct Countdown {
    enum State: Equatable {
        case ready
        case running(deadline: ContinuousClock.Instant)
        case paused(remaining: Duration)
        case finished(at: ContinuousClock.Instant)

        var actionTitle: String {
            switch self {
            case .ready, .finished: "Start"
            case .running: "Pause"
            case .paused: "Resume"
            }
        }

        var accessibilityDescription: String {
            switch self {
            case .ready: "Ready"
            case .running: "Running"
            case .paused: "Paused"
            case .finished: "Finished"
            }
        }
    }

    struct Reading {
        static let doneRevealStepCount = 16

        let remaining: Duration
        var doneRevealStep: Int?
        var timeUntilNextTick: Duration?

        var isFinished: Bool { doneRevealStep != nil }

        var seconds: Int {
            let parts = remaining.components
            return Int(parts.seconds) + (parts.attoseconds > 0 ? 1 : 0)
        }

        var nextTickDelay: TimeInterval? {
            guard let delay = timeUntilNextTick?.components else { return nil }
            return Double(delay.seconds) + Double(delay.attoseconds) / 1e18
        }

        var accessibilityDescription: String {
            let minutes = seconds / 60
            let seconds = seconds % 60
            let minutesText = minutes == 1 ? "1 minute" : "\(minutes) minutes"
            let secondsText = seconds == 1 ? "1 second" : "\(seconds) seconds"
            return "\(minutesText), \(secondsText) remaining"
        }
    }

    private(set) var preset: Preset
    private(set) var state: State = .ready
    private static let doneRevealCount = 3
    private static let doneRevealStepDuration: Duration = .milliseconds(60)
    private static let doneRevealPause: Duration = .milliseconds(240)

    func reading(
        at now: ContinuousClock.Instant,
        wallDate: Date = .now,
        calendar: Calendar = .autoupdatingCurrent,
        reduceMotion: Bool = false,
        displayAsleep: Bool = false
    ) -> Reading {
        var reading = visibleReading(at: now, wallDate: wallDate, calendar: calendar, reduceMotion: reduceMotion)
        if displayAsleep {
            // Nobody can see the digits, so only wake up again for the chime.
            if case .running = state {
                reading.timeUntilNextTick = reading.remaining
            } else {
                reading.timeUntilNextTick = nil
            }
        }
        return reading
    }

    private func visibleReading(
        at now: ContinuousClock.Instant,
        wallDate: Date,
        calendar: Calendar,
        reduceMotion: Bool
    ) -> Reading {
        let remaining: Duration
        switch state {
        case .ready:
            remaining = preset.duration(from: wallDate, calendar: calendar)
            if preset != .nextHour {
                return Reading(remaining: remaining)
            }
        case .paused(let remaining):
            return Reading(remaining: remaining)
        case .running(let deadline):
            remaining = max(.zero, now.duration(to: deadline))
        case .finished(let finishedAt):
            let elapsed = max(.zero, finishedAt.duration(to: now))
            let stepDuration = Self.doneRevealStepDuration
            let stepCount = Reading.doneRevealStepCount
            let revealDuration = stepDuration * stepCount
            let cycleDuration = revealDuration + Self.doneRevealPause
            let totalDuration = cycleDuration * (Self.doneRevealCount - 1) + revealDuration
            guard !reduceMotion, elapsed < totalDuration else {
                return Reading(remaining: .zero, doneRevealStep: stepCount)
            }

            let cycle = Int(elapsed / cycleDuration)
            let elapsedInCycle = elapsed - cycleDuration * cycle
            let step = min(stepCount, Int(elapsedInCycle / stepDuration))
            let nextTick = step == stepCount ? cycleDuration : stepDuration * (step + 1)
            return Reading(
                remaining: .zero,
                doneRevealStep: step,
                timeUntilNextTick: nextTick - elapsedInCycle
            )
        }

        var reading = Reading(remaining: remaining)
        if reading.seconds > 0 {
            reading.timeUntilNextTick = remaining - .seconds(reading.seconds - 1)
        }
        return reading
    }

    mutating func toggle(
        at now: ContinuousClock.Instant,
        wallDate: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        switch state {
        case .ready, .finished:
            state = .running(deadline: now.advanced(by: preset.duration(from: wallDate, calendar: calendar)))
        case .running(let deadline) where now < deadline:
            state = .paused(remaining: now.duration(to: deadline))
        case .running:
            break
        case .paused(let remaining):
            let duration = preset == .nextHour ? preset.duration(from: wallDate, calendar: calendar) : remaining
            state = .running(deadline: now.advanced(by: duration))
        }
    }

    mutating func reset() {
        state = .ready
    }

    mutating func select(_ preset: Preset) {
        guard self.preset != preset else { return }
        self.preset = preset
        reset()
    }

    /// Returns true once per completion so the menu bar can play the chime.
    mutating func advance(at now: ContinuousClock.Instant) -> Bool {
        guard case .running(let deadline) = state, now >= deadline else { return false }
        state = .finished(at: now)
        return true
    }
}
