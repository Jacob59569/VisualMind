import Foundation

/// Откладывает действие: если его вызывают снова раньше `delay`, таймер сбрасывается.
/// Так запись на диск происходит один раз после паузы в наборе, а не на каждую букву.
final class Debouncer {
    private let delay: TimeInterval
    private var work: DispatchWorkItem?

    init(delay: TimeInterval) { self.delay = delay }

    func schedule(_ action: @escaping () -> Void) {
        work?.cancel()
        let item = DispatchWorkItem(block: action)
        work = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    /// Выполнить отложенное действие прямо сейчас (например, перед выходом).
    func flush() {
        guard let item = work, !item.isCancelled else { return }
        item.cancel()
        work = nil
        item.perform()
    }

    func cancel() {
        work?.cancel()
        work = nil
    }
}
