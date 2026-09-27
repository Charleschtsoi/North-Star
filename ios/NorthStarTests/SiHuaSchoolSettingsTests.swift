import XCTest
@testable import NorthStar

/// NS-48 — 四化派別 settings + chart regeneration contracts.
final class SiHuaSchoolSettingsTests: XCTestCase {
    func testDefaultSchoolIsZhongzhou() {
        let defaults = UserDefaults(suiteName: "ns48.sihua.\(UUID().uuidString)")!
        let store = AppPreferencesStore(defaults: defaults)
        XCTAssertEqual(store.sihuaSchool, .zhongzhou)
        XCTAssertEqual(store.sihuaSchool.labelZh, "中州派")
    }

    func testSchoolLabelsCoverSpec() {
        let labels = AppPreferencesStore.SihuaSchool.allCases.map(\.labelZh)
        XCTAssertTrue(labels.contains("中州派"))
        XCTAssertTrue(labels.contains("三合派"))
        XCTAssertTrue(labels.contains("自訂"))
    }

    func testSanheDivergesOnWuGengRenKe() {
        let zz = SiHuaOverlayEngine.zhongzhouByStem
        let sh = SiHuaOverlayEngine.sanheByStem
        for stem in ["甲", "乙", "丙", "丁", "己", "辛", "癸"] {
            XCTAssertEqual(zz[stem], sh[stem], stem)
        }
        XCTAssertEqual(sh["戊"]?["化科"], "太陽")
        XCTAssertEqual(sh["庚"]?["化科"], "天府")
        XCTAssertEqual(sh["壬"]?["化科"], "天府")
        XCTAssertNotEqual(zz["戊"]?["化科"], sh["戊"]?["化科"])
    }

    func testCustomTableSeedMatchesZhongzhou() {
        let seed = AppPreferencesStore.defaultCustomTable()
        XCTAssertEqual(seed["甲"]?["lu"], "廉貞")
        XCTAssertEqual(seed.count, 10)
        XCTAssertEqual(AppPreferencesStore.stemsZh.count, 10)
        XCTAssertFalse(AppPreferencesStore.mappableStarsZh.isEmpty)
    }

    func testTransformsSchoolParameter() {
        let zz = SiHuaOverlayEngine.transforms(stemZh: "庚", layer: .natal, school: "zhongzhou")
        let sh = SiHuaOverlayEngine.transforms(stemZh: "庚", layer: .natal, school: "sanhe")
        XCTAssertEqual(zz.first(where: { $0.kindZh == "化科" })?.starNameZh, "太陰")
        XCTAssertEqual(sh.first(where: { $0.kindZh == "化科" })?.starNameZh, "天府")
    }

    func testGenerateRequestReadsSchoolPreference() {
        let previous = UserDefaults.standard.string(forKey: "northstar.prefs.sihuaSchool")
        UserDefaults.standard.set("sanhe", forKey: "northstar.prefs.sihuaSchool")
        defer {
            if let previous {
                UserDefaults.standard.set(previous, forKey: "northstar.prefs.sihuaSchool")
            } else {
                UserDefaults.standard.removeObject(forKey: "northstar.prefs.sihuaSchool")
            }
        }

        let profile = LocalUserProfile(
            displayName: "測",
            gender: "male",
            birthYear: 1990,
            birthMonth: 7,
            birthDay: 18,
            birthHour: 14,
            birthMinute: 5,
            hasCompletedOnboarding: true
        )
        let req = profile.makeGenerateRequest()
        XCTAssertEqual(req.sihuaSchool, "sanhe")
    }

    func testExplicitSchoolOverride() {
        let profile = LocalUserProfile(displayName: "測", hasCompletedOnboarding: true)
        let req = profile.makeGenerateRequest(sihuaSchool: "custom")
        XCTAssertEqual(req.sihuaSchool, "custom")
        XCTAssertNotNil(req.sihuaCustomTable)
        XCTAssertEqual(req.sihuaCustomTable?["甲"]?["lu"], "廉貞")
    }
}
