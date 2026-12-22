import Foundation
import Testing
@testable import ZoneTimer

struct CountdownTests {
    let start = ContinuousClock().now

    @Test(arguments: Preset.fixedDurations)
    func presetsStartAtTheirFullDuration(preset: Preset) {
        let duration = Duration.seconds(preset.rawValue * 60)
        var countdown = Countdown(preset: preset)
        #expect(countdown.state == .ready)
        #expect(countdown.reading(at: start).seconds == preset.rawValue * 60)
        countdown.toggle(at: start)
        #expect(countdown.state == .running(deadline: start.advanced(by: duration)))
        #expect(countdown.reading(at: start.advanced(by: .seconds(1))).seconds == preset.rawValue * 60 - 1)
    }

    @Test
    func pausePreservesFractionalTimeAcrossLongDelays() {
        var countdown = Countdown(preset: .five)
        countdown.toggle(at: start)
        countdown.toggle(at: start.advanced(by: .milliseconds(1_250)))
        #expect(countdown.state == .paused(remaining: .milliseconds(298_750)))

        let later = start.advanced(by: .seconds(1_000))
        let finishedWhilePaused = countdown.advance(at: later)
        #expect(!finishedWhilePaused)
        #expect(countdown.reading(at: later).seconds == 299)
        countdown.toggle(at: later)
        #expect(countdown.reading(at: later).nextTickDelay == 0.75)
        #expect(countdown.reading(at: later.advanced(by: .milliseconds(750))).seconds == 298)
    }

    @Test
    func overdueCountdownFinishesOnceAndCanRestart() {
        var countdown = Countdown(preset: .five)
        countdown.toggle(at: start)

        let justBeforeDeadline = start.advanced(by: .milliseconds(299_999))
        #expect(countdown.reading(at: justBeforeDeadline).seconds == 1)
        let finishedEarly = countdown.advance(at: justBeforeDeadline)
        #expect(!finishedEarly)

        let afterDeadline = start.advanced(by: .seconds(600))
        countdown.toggle(at: afterDeadline)
        let finishedAfterDelay = countdown.advance(at: afterDeadline)
        let finishedAgain = countdown.advance(at: afterDeadline)
        #expect(finishedAfterDelay)
        #expect(!finishedAgain)
        #expect(countdown.state == .finished(at: afterDeadline))

        countdown.toggle(at: afterDeadline)
        #expect(countdown.reading(at: afterDeadline).seconds == 300)
        #expect(!countdown.reading(at: afterDeadline).isFinished)
        let afterRestart = afterDeadline.advanced(by: .seconds(3))
        let chimedAfterRestart = countdown.advance(at: afterRestart)
        #expect(!chimedAfterRestart)
        #expect(countdown.reading(at: afterRestart).seconds == 297)
        let finishedOnTime = countdown.advance(at: afterDeadline.advanced(by: .seconds(300)))
        #expect(finishedOnTime)
    }

    @Test(arguments: Preset.fixedDurations)
    func completionRevealsDoneThreeTimesAndKeepsItVisible(preset: Preset) {
        var countdown = Countdown(preset: preset)
        countdown.toggle(at: start)
        let finish = start.advanced(by: .seconds(preset.rawValue * 60))
        let chimed = countdown.advance(at: finish)
        #expect(chimed)

        for revealStart in [0, 1_200, 2_400] {
            for step in 0..<16 {
                let now = finish.advanced(by: .milliseconds(revealStart + step * 60))
                let chimedAgain = countdown.advance(at: now)
                let reading = countdown.reading(at: now)
                #expect(!chimedAgain)
                #expect(reading.isFinished)
                #expect(reading.seconds == 0)
                #expect(reading.doneRevealStep == step)
                #expect(reading.timeUntilNextTick == .milliseconds(60))
            }
        }

        for pauseStart in [960, 2_160] {
            let pause = countdown.reading(at: finish.advanced(by: .milliseconds(pauseStart)))
            #expect(pause.doneRevealStep == 16)
            #expect(pause.timeUntilNextTick == .milliseconds(240))

            let pauseEnd = countdown.reading(at: finish.advanced(by: .milliseconds(pauseStart + 239)))
            #expect(pauseEnd.doneRevealStep == 16)
            #expect(pauseEnd.timeUntilNextTick == .milliseconds(1))
        }

        let lastFrame = countdown.reading(at: finish.advanced(by: .milliseconds(3_359)))
        #expect(lastFrame.doneRevealStep == 15)
        #expect(lastFrame.timeUntilNextTick == .milliseconds(1))

        for elapsed in [Duration.milliseconds(3_360), .seconds(60)] {
            let now = finish.advanced(by: elapsed)
            let chimedAgain = countdown.advance(at: now)
            let reading = countdown.reading(at: now)
            #expect(!chimedAgain)
            #expect(countdown.state == .finished(at: finish))
            #expect(reading.doneRevealStep == 16)
            #expect(reading.nextTickDelay == nil)
        }

        let reducedMotion = countdown.reading(at: finish, reduceMotion: true)
        #expect(reducedMotion.doneRevealStep == 16)
        #expect(reducedMotion.nextTickDelay == nil)
    }

    @Test
    func sleepingDisplayOnlyWakesForTheDeadline() {
        var countdown = Countdown(preset: .five)
        countdown.toggle(at: start)
        let now = start.advanced(by: .milliseconds(1_250))
        #expect(countdown.reading(at: now).timeUntilNextTick == .milliseconds(750))
        #expect(countdown.reading(at: now, displayAsleep: true).timeUntilNextTick == .milliseconds(298_750))

        let finish = start.advanced(by: .seconds(300))
        let chimed = countdown.advance(at: finish)
        #expect(chimed)
        #expect(countdown.reading(at: finish, displayAsleep: true).timeUntilNextTick == nil)

        let nextHour = Countdown(preset: .nextHour)
        #expect(nextHour.reading(at: start).timeUntilNextTick != nil)
        #expect(nextHour.reading(at: start, displayAsleep: true).timeUntilNextTick == nil)
    }

    @Test
    func resetReadiesThePresetFromEveryState() {
        let deadline = start.advanced(by: .seconds(900))
        let states: [Countdown.State] = [
            .ready, .running(deadline: deadline), .paused(remaining: .seconds(9)), .finished(at: start),
        ]
        for state in states {
            var countdown = Countdown(preset: .fifteen, state: state)
            countdown.reset()
            #expect(countdown.state == .ready)
            #expect(countdown.reading(at: start).seconds == 900)
            let finishedAfterReset = countdown.advance(at: deadline)
            #expect(!finishedAfterReset)
        }
    }

    @Test
    func selectingADifferentPresetCancelsTheCurrentSession() {
        var countdown = Countdown(preset: .thirty)
        countdown.toggle(at: start)
        countdown.select(.thirty)
        #expect(countdown.state == .running(deadline: start.advanced(by: .seconds(1_800))))

        countdown.select(.fifteen)
        #expect(countdown.preset == .fifteen)
        #expect(countdown.state == .ready)
        #expect(countdown.reading(at: start).seconds == 900)
    }

    @Test
    func nextHourUsesLocalTimeWhenStarted() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Kathmandu"))
        let selectionDate = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 11, day: 26, hour: 14, minute: 37, second: 30
        )))
        var countdown = Countdown(preset: .nextHour)
        let preview = countdown.reading(at: start, wallDate: selectionDate, calendar: calendar)
        #expect(preview.seconds == 1_350)
        #expect(preview.nextTickDelay == 1)

        let pressedStart = start.advanced(by: .seconds(30))
        let startDate = selectionDate.addingTimeInterval(30)
        countdown.toggle(at: pressedStart, wallDate: startDate, calendar: calendar)
        let nextHour = pressedStart.advanced(by: .seconds(1_320))
        #expect(countdown.state == .running(deadline: nextHour))
        let finishedEarly = countdown.advance(at: nextHour.advanced(by: .nanoseconds(-1)))
        let finishedAtHour = countdown.advance(at: nextHour)
        #expect(!finishedEarly)
        #expect(finishedAtHour)
    }

    @Test
    func resumingOnTheHourTargetsTheFollowingHour() throws {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let wallDate = try #require(ISO8601DateFormatter().date(from: "2026-11-26T14:59:00Z"))
        var countdown = Countdown(preset: .nextHour)
        countdown.toggle(at: start, wallDate: wallDate, calendar: calendar)
        countdown.toggle(at: start.advanced(by: .seconds(30)))
        #expect(countdown.state == .paused(remaining: .seconds(30)))

        let resumeTime = start.advanced(by: .seconds(60))
        countdown.toggle(at: resumeTime, wallDate: wallDate.addingTimeInterval(60), calendar: calendar)
        #expect(countdown.state == .running(deadline: resumeTime.advanced(by: .seconds(3_600))))
    }

    @Test
    func nextHourFindsAnActualClockHourAcrossAHalfHourShift() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Australia/Lord_Howe"))
        let wallDate = try #require(ISO8601DateFormatter().date(from: "2026-04-04T14:10:00Z"))

        #expect(Preset.nextHour.duration(from: wallDate, calendar: calendar) == .seconds(4_800))
    }
}
