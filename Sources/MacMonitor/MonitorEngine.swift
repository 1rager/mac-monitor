import AppKit
import MonitorCore

/// Lê as métricas em uso no intervalo escolhido e guarda o histórico.
@MainActor
final class MonitorEngine: ObservableObject {
    /// Sem @Published, que copiaria 15 minutos de todos os históricos a cada leitura.
    private(set) var histories: [MetricID: History] = [:]
    private(set) var now = MonitorEngine.clock()
    var onUpdate: (() -> Void)?

    private enum PauseReason { case sleep, screenOff }

    private let sampler = Sampler()
    private var metrics: Set<MetricID> = []
    private var interval: TimeInterval = 1
    private var timer: Timer?
    private var pauses: Set<PauseReason> = []
    private var isSampling = false
    private var lastTick = -TimeInterval.infinity
    /// Muda a cada pausa, para descartar uma leitura que ainda estava em andamento.
    private var generation = 0

    init() {
        observe(NSWorkspace.willSleepNotification) { $0.pause(.sleep) }
        observe(NSWorkspace.didWakeNotification) { $0.resume(.sleep) }
        observe(NSWorkspace.screensDidSleepNotification) { $0.pause(.screenOff) }
        observe(NSWorkspace.screensDidWakeNotification) { $0.resume(.screenOff) }
    }

    func configure(metrics: Set<MetricID>, interval: TimeInterval) {
        guard metrics != self.metrics || interval != self.interval || timer == nil else { return }
        self.metrics = metrics
        self.interval = interval
        objectWillChange.send()
        histories = histories.filter { metrics.contains($0.key) }
        if pauses.isEmpty { start() }
    }

    /// Relógio que continua contando com o Mac dormindo e não muda com o ajuste de hora.
    private static func clock() -> TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000
    }

    private func start() {
        timer?.invalidate()
        timer = nil
        guard !metrics.isEmpty else { return }
        // CPU e rede precisam de duas leituras; a segunda vem em 1 s mesmo com intervalo maior.
        let timer = Timer(fire: Date(timeIntervalSinceNow: 1), interval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = interval * 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        // Duas leituras quase juntas dariam um valor sem sentido; nesse caso basta a de daqui a 1 s.
        if Self.clock() - lastTick >= 0.5 { tick() }
    }

    private func tick() {
        guard !isSampling else { return }
        isSampling = true
        let generation = generation
        let time = Self.clock()
        lastTick = time
        Task {
            let readings = await sampler.sample(metrics, at: time)
            isSampling = false
            guard generation == self.generation else { return }
            record(readings, at: time)
        }
    }

    private func record(_ readings: [MetricID: Reading], at time: TimeInterval) {
        objectWillChange.send()
        for metric in metrics { histories[metric, default: History()].append(readings[metric], at: time) }
        now = time
        onUpdate?()
    }

    private func pause(_ reason: PauseReason) {
        let wasRunning = pauses.isEmpty
        pauses.insert(reason)
        guard wasRunning else { return }
        generation += 1
        timer?.invalidate()
        timer = nil
        record([:], at: Self.clock())
        Task { await sampler.reset() }
    }

    private func resume(_ reason: PauseReason) {
        guard pauses.remove(reason) != nil, pauses.isEmpty else { return }
        Task {
            await sampler.reset()
            if pauses.isEmpty { start() }
        }
    }

    private func observe(_ name: Notification.Name, _ action: @escaping @MainActor (MonitorEngine) -> Void) {
        NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        }
    }
}
