import Testing
@testable import FocusCore

@Test func menuBarTimeStaysShort() {
    #expect(menuBarText(1499) == "24:59")
    #expect(menuBarText(3600) == "1:00:00")
    #expect(menuBarText(3601) == "1h 01m")
    #expect(menuBarText(6000) == "1h 40m")
}
