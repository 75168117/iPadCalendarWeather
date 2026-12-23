import Foundation
import CoreLocation

// MARK: - 城市

struct City: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let lat: Double
    let lon: Double

    init(name: String, lat: Double, lon: Double) {
        self.id = name
        self.name = name
        self.lat = lat
        self.lon = lon
    }
}

let presetCities: [City] = [
    City(name: "东莞", lat: 23.0207, lon: 113.7518),
    City(name: "广州", lat: 23.1291, lon: 113.2644),
    City(name: "深圳", lat: 22.5431, lon: 114.0579),
    City(name: "北京", lat: 39.9042, lon: 116.4074),
    City(name: "上海", lat: 31.2304, lon: 121.4737),
    City(name: "杭州", lat: 30.2741, lon: 120.1551),
    City(name: "成都", lat: 30.5728, lon: 104.0668),
    City(name: "重庆", lat: 29.5630, lon: 106.5516),
    City(name: "武汉", lat: 30.5928, lon: 114.3055),
    City(name: "西安", lat: 34.3416, lon: 108.9398),
    City(name: "南京", lat: 32.0603, lon: 118.7969),
    City(name: "苏州", lat: 31.2989, lon: 120.5853),
    City(name: "天津", lat: 39.3434, lon: 117.3616),
    City(name: "青岛", lat: 36.0671, lon: 120.3826),
    City(name: "长沙", lat: 28.2282, lon: 112.9388),
    City(name: "厦门", lat: 24.4798, lon: 118.0894),
    City(name: "昆明", lat: 25.0389, lon: 102.7183),
    City(name: "中国香港", lat: 22.3193, lon: 114.1694),
    City(name: "中国澳门", lat: 22.1987, lon: 113.5439),
    City(name: "中国台北", lat: 25.0330, lon: 121.5654)
]

// MARK: - 天气数据

struct ForecastDay {
    let name: String
    let text: String
    let icon: String
    let low: Int
    let high: Int
}

struct WeatherData {
    let temp: Int
    let feel: String
    let humidity: Int
    let pm25: Int?
    let condition: String
    let icon: String
    let wind: String
    let days: [ForecastDay]
}

// MARK: - Open-Meteo 响应模型

private struct ForecastResponse: Codable {
    let current: Current
    let daily: Daily
    struct Current: Codable {
        let temperature2m: Double
        let relativeHumidity2m: Int
        let apparentTemperature: Double
        let weatherCode: Int
        let windSpeed10m: Double
        let windDirection10m: Double
        enum CodingKeys: String, CodingKey {
            case temperature2m = "temperature_2m"
            case relativeHumidity2m = "relative_humidity_2m"
            case apparentTemperature = "apparent_temperature"
            case weatherCode = "weather_code"
            case windSpeed10m = "wind_speed_10m"
            case windDirection10m = "wind_direction_10m"
        }
    }
    struct Daily: Codable {
        let weatherCode: [Int]
        let temperature2mMax: [Double]
        let temperature2mMin: [Double]
        enum CodingKeys: String, CodingKey {
            case weatherCode = "weather_code"
            case temperature2mMax = "temperature_2m_max"
            case temperature2mMin = "temperature_2m_min"
        }
    }
}

private struct AirResponse: Codable {
    let current: Current
    struct Current: Codable {
        let pm2_5: Double
    }
}

// MARK: - WMO 天气代码映射

enum WeatherCode {
    static func map(_ code: Int) -> (String, String) {
        switch code {
        case 0:  return ("晴", "sun")
        case 1:  return ("大部晴朗", "sun")
        case 2:  return ("多云", "partly")
        case 3:  return ("阴", "cloud")
        case 45, 48: return ("雾", "fog")
        case 51, 53, 55, 56, 57: return ("小雨", "rain")
        case 61: return ("小雨", "rain")
        case 63: return ("中雨", "rain")
        case 65: return ("大雨", "rain")
        case 66, 67: return ("冻雨", "rain")
        case 71: return ("小雪", "snow")
        case 73: return ("中雪", "snow")
        case 75: return ("大雪", "snow")
        case 77: return ("雪粒", "snow")
        case 80, 81, 82: return ("阵雨", "rain")
        case 85, 86: return ("阵雪", "snow")
        case 95, 96, 99: return ("雷阵雨", "thunder")
        default: return ("多云", "partly")
        }
    }

    static func windDirection(_ deg: Double) -> String {
        let dirs = ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
        let idx = Int((deg.truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360) / 45.0 + 0.5) % 8
        return dirs[idx] + "风"
    }

    static func windLevel(_ kmh: Double) -> Int {
        let limits = [1.0, 5, 11, 19, 28, 38, 49, 61, 74, 88, 102, 117]
        var level = 0
        while level < limits.count && kmh >= limits[level] { level += 1 }
        return level
    }
}

// MARK: - 天气服务

@MainActor
final class WeatherStore: ObservableObject {
    @Published var city: City
    @Published var weather: WeatherData
    @Published var isLoading = false

    private let defaultsKey = "ipad-weather-city"
    private let customKey = "ipad-weather-custom"

    init() {
        var initial: City = presetCities[0]
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let saved = try? JSONDecoder().decode(City.self, from: data) {
            initial = saved
        }
        self.city = initial
        self.weather = WeatherStore.fallback(for: initial)
    }

    func selectCity(_ city: City) {
        self.city = city
        if let data = try? JSONEncoder().encode(city) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
        Task { await load() }
    }

    func load() async {
        // 先立即显示示例数据，联网成功后再升级为实况
        weather = WeatherStore.fallback(for: city)
        isLoading = true
        defer { isLoading = false }

        let q = "latitude=\(city.lat)&longitude=\(city.lon)&timezone=auto"
        let fURL = URL(string: "https://api.open-meteo.com/v1/forecast?\(q)&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m&daily=weather_code,temperature_2m_max,temperature_2m_min&forecast_days=3")!
        let aURL = URL(string: "https://air-quality-api.open-meteo.com/v1/air-quality?\(q)&current=pm2_5")!

        do {
            async let fReq = URLSession.shared.data(from: fURL)
            async let aReq = URLSession.shared.data(from: aURL)
            let (fData, _) = try await fReq
            let aData = (try? await aReq)?.0
            let f = try JSONDecoder().decode(ForecastResponse.self, from: fData)
            let pm = aData.flatMap { try? JSONDecoder().decode(AirResponse.self, from: $0) }
                .map { Int($0.current.pm2_5.rounded()) }
            let (cond, icon) = WeatherCode.map(f.current.weatherCode)
            let days = zip(zip(f.daily.weatherCode, f.daily.temperature2mMin), f.daily.temperature2mMax)
                .prefix(3)
                .enumerated()
                .map { entry in
                    let idx = entry.offset
                    let ((code, lo), hi) = entry.element
                    let (text, ic) = WeatherCode.map(code)
                    return ForecastDay(name: ["今天", "明天", "后天"][idx],
                                       text: text, icon: ic,
                                       low: Int(lo.rounded()), high: Int(hi.rounded()))
                }
            weather = WeatherData(
                temp: Int(f.current.temperature2m.rounded()),
                feel: String(format: "%.1f", f.current.apparentTemperature),
                humidity: f.current.relativeHumidity2m,
                pm25: pm,
                condition: cond,
                icon: icon,
                wind: WeatherCode.windDirection(f.current.windDirection10m)
                    + " \(WeatherCode.windLevel(f.current.windSpeed10m))级",
                days: Array(days)
            )
        } catch {
            // 保持离线示例数据
        }
    }

    /// 离线示例：基于城市 + 当天日期生成稳定数据
    static func fallback(for city: City) -> WeatherData {
        let seed = city.name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            + Calendar.current.component(.day, from: Date())
        let codes = [0, 1, 2, 3, 61, 80, 2, 0]
        let base = 14 + seed % 9
        let todayCode = codes[seed % codes.count]
        let days = (0..<3).map { i -> ForecastDay in
            let c = codes[(seed + i * 3) % codes.count]
            let (text, icon) = WeatherCode.map(c)
            return ForecastDay(name: ["今天", "明天", "后天"][i], text: text, icon: icon,
                               low: base - 5 + i, high: base + 3 + (seed + i) % 4)
        }
        let (cond, icon) = WeatherCode.map(todayCode)
        return WeatherData(
            temp: base,
            feel: String(format: "%.1f", Double(base) - 1.5),
            humidity: 45 + seed % 38,
            pm25: 28 + seed % 40,
            condition: cond,
            icon: icon,
            wind: WeatherCode.windDirection(Double(seed * 37 % 360))
                + " \(WeatherCode.windLevel(Double(8 + seed % 20)))级",
            days: days
        )
    }
}

// MARK: - 定位代理

final class LocationDelegate: NSObject, CLLocationManagerDelegate {
    var onLocation: ((CLLocation) -> Void)?
    var onError: (() -> Void)?

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last { onLocation?(loc) }
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        onError?()
    }
}
