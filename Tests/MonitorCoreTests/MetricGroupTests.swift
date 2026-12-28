import Testing
@testable import MonitorCore

@Test func tabsFollowSpec() {
    let expected: [MetricGroup: Int] = [
        .cpu: 0, .gpu: 0, .temperature: 0, .memory: 1, .battery: 2, .disk: 3, .network: 4,
    ]
    for group in MetricGroup.allCases {
        #expect(group.activityMonitorTab == expected[group])
    }
}
