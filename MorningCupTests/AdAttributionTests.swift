import Foundation
import Testing
@testable import MorningCup

private final class AdSpy: AdReporting {
    private(set) var reported: [AdEvent] = []
    func report(_ event: AdEvent) { reported.append(event) }
}

struct AdAttributionTests {
    @Test func configDecodesFromPlist() throws {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>
        <key>appID</key><string>1234567890</string>
        <key>clientToken</key><string>abc</string>
        </dict></plist>
        """
        let config = try AdsConfig.decode(Data(plist.utf8))
        #expect(config == AdsConfig(appID: "1234567890", clientToken: "abc"))
    }

    @Test func configWithoutClientTokenIsRejected() {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>appID</key><string>1</string></dict></plist>
        """
        #expect(throws: (any Error).self) { try AdsConfig.decode(Data(plist.utf8)) }
    }

    @Test func onboardingIsReportedOnce() {
        let defaults = UserDefaults(suiteName: "ads-\(UUID().uuidString)")!
        let spy = AdSpy()
        let model = AppModel(preferences: PreferencesStore(defaults: defaults), events: LocalEventLog(defaults: defaults), ads: spy, widget: NoWidget())

        model.completeOnboarding()
        model.completeOnboarding()

        #expect(spy.reported == [.onboardingCompleted])
    }
}
