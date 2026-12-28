import Testing
@testable import MonitorCore

@Test func desktopMacDoesNotOfferBatteryMetrics() {
    let missing = ThisMac.missingMetrics(hasBattery: false, cores: [.performance, .efficiency])
    #expect(missing == [.batteryCharge, .batteryPower, .batteryHealth, .batteryTime, .temperatureBattery])
    #expect(ThisMac.missingMetrics(hasBattery: true, cores: [.performance, .efficiency]).isEmpty)
}

@Test func missingCoreKindIsNotOffered() {
    #expect(ThisMac.missingMetrics(hasBattery: true, cores: [.performance]) == [.cpuEfficiency])
    #expect(ThisMac.missingMetrics(hasBattery: true, cores: []) == [.cpuPerformance, .cpuEfficiency])
}

@Test func chipSensorsOfOtherGenerationsCount() {
    for name in ["PMU tdie1", "PMU2 tdie4", "pACC MTR Temp Sensor2", "eACC MTR Temp Sensor0"] {
        #expect(TemperatureReader.isNeeded(name, for: [.temperatureChip]), "\(name)")
    }
    #expect(!TemperatureReader.isNeeded("PMU tcal", for: [.temperatureChip]))
}
