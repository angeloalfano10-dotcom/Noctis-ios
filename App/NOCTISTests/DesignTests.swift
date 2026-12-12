import UIKit
import XCTest
@testable import NOCTIS

/// Checks on the look of the app that need the real fonts and files: run on the simulator.
final class DesignTests: XCTestCase {
    func testManropeIsBundledInAllFiveWeights() {
        for weight in ManropeWeight.allCases {
            XCTAssertNotNil(UIFont(name: weight.fontName, size: 16), "\(weight.fontName) is not registered. Check UIAppFonts in project.yml.")
        }
    }

    func testEachWeightIsReallyHeavierThanTheLast() {
        let sample = "Own your off hours" as NSString
        var last: CGFloat = 0
        for weight in ManropeWeight.allCases {
            let font = UIFont(name: weight.fontName, size: 44)!
            let width = sample.size(withAttributes: [.font: font]).width
            XCTAssertGreaterThan(width, last, "\(weight.fontName) should be wider than the weight before it.")
            last = width
        }
    }

    func testTextStaysReadableOnEveryBackground() {
        let pairs: [(String, UIColor, UIColor, Double)] = [
            ("cream on night", UIColor(Ink.cream), UIColor(Ink.night), 12),
            ("muted on night", UIColor(Ink.muted), UIColor(Ink.night), 4.5),
            ("muted on tile", UIColor(Ink.muted), UIColor(Ink.tile), 4.5),
            ("muted on selected card", UIColor(Ink.muted), UIColor(Ink.pebble), 4.0),
            ("dawn on tile", UIColor(Ink.dawn), UIColor(Ink.tile), 7),
            ("button text on button", UIColor(Ink.buttonInk), UIColor(Ink.button), 12),
            ("error on night", UIColor(Ink.error), UIColor(Ink.night), 4.5),
            ("error on tile", UIColor(Ink.error), UIColor(Ink.tile), 4.5),
            ("increased-contrast muted on tile", UIColor(Ink.mutedStrong), UIColor(Ink.tile), 7),
        ]
        for (name, foreground, background, needed) in pairs {
            let ratio = Self.contrast(foreground, background)
            XCTAssertGreaterThanOrEqual(ratio, needed, "\(name): contrast \(String(format: "%.2f", ratio)) is under \(needed)")
        }
    }

    func testLicenceAndPrivacyManifestShipInTheApp() {
        XCTAssertNotNil(Bundle.main.url(forResource: "OFL-Manrope", withExtension: "txt"), "The Manrope licence must ship in the app.")
        XCTAssertNotNil(Bundle.main.url(forResource: "Apache-2.0", withExtension: "txt"), "The Apache licence text must ship in the app.")
        XCTAssertNotNil(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"), "The privacy manifest must ship in the app.")
    }

    func testLicenceTextsReadOnAPhone() {
        XCTAssertFalse(Licences.ofl.isEmpty)
        XCTAssertTrue(Licences.apache.contains("Apache License"))
        XCTAssertFalse(Licences.apache.contains("\n    "), "Hard line breaks and indents inside paragraphs are taken out.")
        XCTAssertEqual(Licences.reflow("one\ntwo\n\nthree   four\n"), "one two\n\nthree four")
    }

    func testAppNeverAsksForTheMicrophoneOrLocation() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertNil(info["NSMicrophoneUsageDescription"])
        XCTAssertNil(info["NSLocationWhenInUseUsageDescription"])
        XCTAssertNil(info["NSCameraUsageDescription"])
    }

    func testGlyphsAllHaveShapes() {
        for name in GlyphCache.paths.keys {
            XCTAssertFalse(GlyphCache.paths[name]!.boundingRect.isEmpty, "\(name) has no shape")
        }
    }

    // MARK: WCAG contrast

    private static func luminance(_ color: UIColor) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func channel(_ c: CGFloat) -> Double {
            let v = Double(c)
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    private static func contrast(_ a: UIColor, _ b: UIColor) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
