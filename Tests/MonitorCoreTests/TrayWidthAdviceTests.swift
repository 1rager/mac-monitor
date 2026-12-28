import Testing
@testable import MonitorCore

@Test func adviceUsesRealVisibilityFirst() {
    #expect(TrayWidthAdvice(trayWidth: 100, notchSideWidth: 918, isHidden: true) == .hidden)
}

@Test func adviceEstimatesFromNotchSpace() {
    #expect(TrayWidthAdvice(trayWidth: 270, notchSideWidth: 918, isHidden: false) == .fits)
    #expect(TrayWidthAdvice(trayWidth: 290, notchSideWidth: 918, isHidden: false) == .risky)
    #expect(TrayWidthAdvice(trayWidth: 900, notchSideWidth: nil, isHidden: false) == .fits)
}
