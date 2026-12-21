import Foundation
import CoreLocation

/// Current conditions and a seven-day high forecast for the user's ZIP code.
struct WeatherSnapshot: Sendable {
    struct Day: Identifiable, Sendable {
        let date: Date
        let highF: Int

        var id: Date { date }

        var weekday: String { date.formatted(.dateTime.weekday(.abbreviated)) }
    }

    let currentF: Int
    let feelsLikeF: Int
    /// Today first, seven days total.
    let days: [Day]

    var todayHighF: Int { days.first?.highF ?? currentF }

    /// National Weather Service heat advisories commonly start around 95°F.
    var isHeatAdvisory: Bool { todayHighF >= 95 }
}

/// Fetches weather from Open-Meteo, a free forecast API that needs no account or key.
enum WeatherService {
    enum WeatherError: LocalizedError {
        case unknownLocation
        case badResponse

        var errorDescription: String? {
            switch self {
            case .unknownLocation: "We couldn't find that ZIP code."
            case .badResponse: "The weather service returned an unexpected response."
            }
        }
    }

    static func fetch(zipCode: String) async throws -> WeatherSnapshot {
        let placemarks = try await CLGeocoder().geocodeAddressString("\(zipCode), USA")
        guard let coordinate = placemarks.first?.location?.coordinate else {
            throw WeatherError.unknownLocation
        }

        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(coordinate.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature"),
            URLQueryItem(name: "daily", value: "temperature_2m_max"),
            URLQueryItem(name: "temperature_unit", value: "fahrenheit"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "7")
        ]

        guard let url = components.url else { throw WeatherError.badResponse }
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(Response.self, from: data)

        let days = zip(response.daily.time, response.daily.temperatureMax).compactMap { time, high -> WeatherSnapshot.Day? in
            guard let date = DateFormatters.day.date(from: time) else { return nil }
            return WeatherSnapshot.Day(date: date, highF: Int(high.rounded()))
        }

        return WeatherSnapshot(
            currentF: Int(response.current.temperature.rounded()),
            feelsLikeF: Int(response.current.apparentTemperature.rounded()),
            days: days
        )
    }

    // MARK: - Response Shape

    private struct Response: Decodable {
        let current: Current
        let daily: Daily

        struct Current: Decodable {
            let temperature: Double
            let apparentTemperature: Double

            enum CodingKeys: String, CodingKey {
                case temperature = "temperature_2m"
                case apparentTemperature = "apparent_temperature"
            }
        }

        struct Daily: Decodable {
            let time: [String]
            let temperatureMax: [Double]

            enum CodingKeys: String, CodingKey {
                case time
                case temperatureMax = "temperature_2m_max"
            }
        }
    }
}
