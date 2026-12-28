import AppKit
import MonitorCore
import WidgetKit

/// Abastece os widgets da Apple: guarda um ponto por minuto das métricas que eles usam
/// e grava na pasta compartilhada quando algum pede. Sem widgets, não faz nada.
@MainActor
final class WidgetService {
    private let folder: WidgetFolder?
    /// Separado do tray: entre duas leituras daqui passa um minuto, e a taxa é a média dele.
    private let sampler = Sampler(longestGap: WidgetRecord.longestStep)
    private var records: [MetricID: WidgetRecord] = [:]
    private var timer: Timer?
    private var lastSample: (metrics: Set<MetricID>, time: TimeInterval)?
    private var isSampling = false
    private var requestedAgain = false
    private var ticks = 0
    /// Leituras ainda não gravadas. Sem elas, um pedido repetido não regrava os mesmos arquivos.
    private var hasUnsaved = false
    private var savedOptions: WidgetFolder.Options?

    init() {
        // Fora do app instalado não há direito à pasta, e o macOS pediria permissão.
        folder = Bundle.main.bundleIdentifier == "local.macmonitor" && DebugOptions.settingsFile == nil ? .shared() : nil
        guard let folder else { return }
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(),
            { _, observer, _, _, _ in
                guard let observer else { return }
                // Vive enquanto o app estiver aberto.
                let service = Unmanaged<WidgetService>.fromOpaque(observer).takeUnretainedValue()
                MainActor.assumeIsolated { service.answer() }
            }, WidgetFolder.requestNotification as CFString, nil, .deliverImmediately)
        let wanted = folder.wanted(at: .now)
        guard !wanted.isEmpty else { return }
        start()
        let oldest = wanted.map { folder.record(for: $0)?.latestTime ?? .distantPast }.min() ?? .distantPast
        // O app ficou fechado: os widgets mostram números antigos.
        if Date.now.timeIntervalSince(oldest) > 900 { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// Idioma, unidade ou tema mudou: aí sim os widgets precisam ser refeitos.
    func update(_ settings: AppSettings) {
        guard let folder else { return }
        let options = WidgetFolder.Options(language: settings.general.language, networkUnit: settings.general.networkUnit,
                                           theme: settings.desktop.theme, missing: ThisMac.missingMetrics.sorted { $0.rawValue < $1.rawValue })
        // Chamada a cada mudança nas configurações: o arquivo só é lido na primeira.
        let saved = savedOptions ?? folder.options()
        savedOptions = saved
        guard saved != options, (try? folder.save(options)) != nil else { return }
        savedOptions = options
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Ao sair do app.
    func flush() { for record in records.values { try? folder?.save(record) } }

    // MARK: Leituras

    private func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
    }

    private func tick() {
        ticks += 1
        // De vez em quando confere se ainda há widgets; sem nenhum, as leituras param.
        guard ticks.isMultiple(of: 10), let folder else { return sample(thenSave: false) }
        Task {
            if let widgets = try? await WidgetCenter.shared.currentConfigurations(), widgets.isEmpty {
                folder.dropRequests(olderThan: 600, at: .now)
            }
            sample(thenSave: false)
        }
    }

    /// Um widget pediu leituras.
    private func answer() {
        if timer == nil { start() }
        sample(thenSave: true)
    }

    private func sample(thenSave: Bool) {
        guard let folder else { return }
        guard !isSampling else {
            requestedAgain = requestedAgain || thenSave
            return
        }
        let metrics = folder.wanted(at: .now)
        guard !metrics.isEmpty else {
            timer?.invalidate()
            timer = nil
            records = [:]
            return
        }
        for metric in metrics where records[metric] == nil { records[metric] = folder.record(for: metric) ?? WidgetRecord(metric: metric) }
        records = records.filter { metrics.contains($0.key) }
        isSampling = true
        Task {
            let now = Self.clock()
            // Taxas precisam de duas leituras; a primeira, ou a que vem depois de uma pausa, espera 1 s pela segunda.
            if let lastSample, metrics.isSubset(of: lastSample.metrics), now - lastSample.time < WidgetRecord.longestStep {
                if now - lastSample.time >= 5 { await record(metrics) }
            } else {
                await sampler.reset()
                _ = await sampler.sample(metrics, at: now)
                try? await Task.sleep(for: .seconds(1))
                await record(metrics)
            }
            if thenSave, hasUnsaved, let folder = self.folder {
                hasUnsaved = false
                // Fora da tela principal: um dia inteiro de leituras leva alguns milissegundos por métrica.
                let current = metrics.compactMap { records[$0] }
                await Task.detached(priority: .utility) { for record in current { try? folder.save(record) } }.value
            }
            isSampling = false
            if requestedAgain {
                requestedAgain = false
                sample(thenSave: true)
            }
        }
    }

    private func record(_ metrics: Set<MetricID>) async {
        let time = Self.clock()
        let readings = await sampler.sample(metrics, at: time)
        lastSample = (metrics, time)
        hasUnsaved = true
        for metric in metrics { records[metric]?.append(readings[metric], at: Date.now.timeIntervalSince1970) }
    }

    private static func clock() -> TimeInterval { TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000 }
}
