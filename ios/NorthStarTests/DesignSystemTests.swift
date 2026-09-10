import XCTest
@testable import NorthStar

/// NS-41 — 水墨 design system tokens, type, motion, iconography.
final class DesignSystemTests: XCTestCase {

    // MARK: - Tokens: 墨黑 / 硃紅 / Gold / Parchment

    func testPrimaryTokenHexMatchesProductSpec41() {
        XCTAssertEqual(DesignTokens.inkHex, "#1A1A1A")
        XCTAssertEqual(DesignTokens.cinnabarHex, "#C41E3A")
        XCTAssertEqual(DesignTokens.goldHex, "#D4AF37")
        XCTAssertEqual(DesignTokens.parchmentHex, "#F5F0E8")
        XCTAssertEqual(DesignTokens.voidHex, "#0C0C0C")
        XCTAssertEqual(DesignTokens.primaryHexByName["ink"], "#1A1A1A")
        XCTAssertEqual(InkTabBarAppearance.tokenHexSnapshot["cinnabar"], DesignTokens.cinnabarHex)
    }

    func testAssetCatalogColorsetNames() {
        XCTAssertEqual(
            Set(DesignTokens.assetCatalogNames),
            Set(["Ink", "Cinnabar", "Gold", "Parchment"])
        )
    }

    // MARK: - Fonts: 思源宋體 / PingFang / 篆書

    func testFontContractNames() {
        let fonts = NorthStarType.fontContract
        XCTAssertEqual(fonts["heading"], "NotoSerifCJKtc-SemiBold")
        XCTAssertEqual(fonts["body"], "PingFangTC-Regular")
        XCTAssertEqual(fonts["seal"], "STZhongsong")
        XCTAssertFalse(NorthStarType.headingFontName.isEmpty)
        XCTAssertFalse(NorthStarType.bodyFontName.isEmpty)
        // Fonts resolve without crashing (system fallbacks OK on simulator).
        _ = NorthStarType.display(28)
        _ = NorthStarType.body(17)
        _ = NorthStarType.seal(20)
    }

    // MARK: - Dark default + light variant

    func testDarkModeIsDefaultAppearance() {
        XCTAssertEqual(DesignTokens.defaultAppearance, "dark")
        let defaults = UserDefaults(suiteName: "northstar.tests.design.\(UUID().uuidString)")!
        defer { defaults.removePersistentDomain(forName: defaults.suiteName ?? "") }
        let store = AppPreferencesStore(defaults: defaults)
        XCTAssertEqual(store.appearance, .dark)
        XCTAssertEqual(store.appearance.colorScheme, .dark)
    }

    func testInkPaletteResolvesLightAndDark() {
        let dark = InkPalette.resolve(colorScheme: .dark)
        let light = InkPalette.resolve(colorScheme: .light)
        XCTAssertEqual(dark, .dark)
        XCTAssertEqual(light, .light)
        // Smoke: canvases / accents resolve without trapping.
        _ = dark.canvas
        _ = light.canvas
        _ = dark.primaryText
        _ = light.primaryText
        _ = dark.accent
        _ = light.highlight
    }

    // MARK: - Style modifiers + motion primitives

    func testMotionPrimitiveNames() {
        XCTAssertEqual(
            Set(InkMotion.primitiveNames),
            Set(["inkDissolve", "taijiSpinner", "pillarFlip", "starShimmer"])
        )
        XCTAssertGreaterThan(InkMotion.inkDissolveDuration, 0)
        XCTAssertGreaterThan(InkMotion.taijiPeriod, 0)
        XCTAssertGreaterThan(InkMotion.pillarFlipDuration, 0)
        XCTAssertGreaterThan(InkMotion.starShimmerPeriod, 0)
    }

    func testTaijiDiskPathIsNonEmpty() {
        let path = TaijiDisk().path(in: CGRect(x: 0, y: 0, width: 44, height: 44))
        XCTAssertFalse(path.isEmpty)
    }

    // MARK: - Iconography: unique 十四主星 glyphs

    func testFourteenMajorStarsHaveUniqueGlyphs() {
        XCTAssertEqual(MajorStarIcons.allZh.count, 14)
        XCTAssertEqual(MajorStarIcons.glyphKeys.count, 14)
        XCTAssertTrue(MajorStarIcons.allGlyphKeysUnique)
        for name in MajorStarIcons.allZh {
            XCTAssertTrue(MajorStarIcons.hasUniqueGlyph(name), "Missing glyph for \(name)")
            let path = MajorStarGlyph(nameZh: name).path(in: CGRect(x: 0, y: 0, width: 24, height: 24))
            XCTAssertFalse(path.isEmpty, "Empty path for \(name)")
        }
        // Align with engine brightness major list.
        XCTAssertEqual(MajorStarIcons.allZh, StarBrightness.majorStarsZh)
    }
}
