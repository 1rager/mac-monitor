public enum MetricGroup: String, Codable, CaseIterable, Sendable {
    case cpu, memory, gpu, network, disk, battery, temperature

    /// Valor da preferência `SelectedTab` do Monitor de Atividade.
    public var activityMonitorTab: Int {
        switch self {
        case .cpu, .gpu, .temperature: 0
        case .memory: 1
        case .battery: 2
        case .disk: 3
        case .network: 4
        }
    }
}
