import XCTest
@testable import NoctisCore

final class CompanionTests: XCTestCase {
    func testProfilesAndWindDown() {
        XCTAssertTrue(WakeProfile.defaults.allSatisfy(\.valid))
        XCTAssertEqual(Set(WakeProfile.defaults.map { $0.alarm.id }).count,1)
        let date = Date()
        XCTAssertEqual(Ritual().bedtime(for:date,history:[]).date,date.addingTimeInterval(-495*60))
    }
    func testClipAndUnion() {
        let day = Date()
        func interval(_ t:Double,_ length:Double) -> DateInterval { DateInterval(start:day.addingTimeInterval(t),duration:length) }
        XCTAssertEqual(WatchSleep.duration([interval(50,60),interval(-10,30),interval(10,20),interval(51,5)],during:interval(0,100)),80)
    }
    func testArchive() throws {
        let code = CompanionArchive.recoveryKey()
        let local = LocalData()
        var bytes = try CompanionArchive(local:local,nights:[]).seal(code)
        XCTAssertEqual(try CompanionArchive.open(bytes,code:code).ritual,local.ritual)
        XCTAssertThrowsError(try CompanionArchive.open(bytes,code:CompanionArchive.recoveryKey()))
        bytes[20] ^= 1
        XCTAssertThrowsError(try CompanionArchive.open(bytes,code:code))
    }
}
