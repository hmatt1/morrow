// Day and night as they are outside. Nobody is asked where they are: the time zone names a city (Resources/zones.json, by app/tools/zones.py), and
// the sun goes up there when it does.
import Foundation

public struct Daylight: Sendable, Equatable {
    /// Degrees.
    let north, east: Double
    private static let zones: [String: [Double]] = Country.read("zones")

    /// offset: seconds from Greenwich, for a zone nobody has heard of.
    public init(zone: String, offset: Int) {
        if let z = Self.zones[zone] { north = z[0]; east = z[1] } else { north = 35; east = Double(offset) / 240 }
    }
    /// How high the sun stands, in degrees: to about a tenth, by the short formulas of the Astronomical Almanac.
    func high(_ s: Second) -> Double {
        let n = Double(s) / 86400 - 10957.5, r = Double.pi / 180, g = (357.528 + 0.9856003 * n) * r
        let way = (280.46 + 0.9856474 * n + 1.915 * sin(g) + 0.02 * sin(2 * g)) * r, tilt = 23.439 * r, up = asin(sin(tilt) * sin(way))
        let turned = (280.46061837 + 360.98564736629 * n + east) * r - atan2(cos(tilt) * sin(way), cos(way))
        return asin(sin(north * r) * sin(up) + cos(north * r) * cos(up) * cos(turned)) / r
    }
    /// 0 day, .5 dusk or dawn, 1 night, and what lies between.
    public func hour(_ s: Second) -> Double { let h = high(s); return 0.5 * (1 - smooth(2, 7, h)) + 0.5 * smooth(-3, -9, h) }
}
