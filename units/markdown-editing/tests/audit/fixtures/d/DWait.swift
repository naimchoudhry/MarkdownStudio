import Foundation

func dWait(timeout: Duration = .seconds(2), _ condition: () -> Bool) async -> Bool {
    let end = ContinuousClock.now + timeout
    while !condition() {
        if ContinuousClock.now > end { return false }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return true
}

/// Polls an async probe until it holds or `timeout` passes.
func dWaitAsync(timeout: Duration = .seconds(2), _ probe: () async -> Bool) async -> Bool {
    let end = ContinuousClock.now + timeout
    while true {
        if await probe() { return true }
        if ContinuousClock.now > end { return false }
        try? await Task.sleep(for: .milliseconds(10))
    }
}
