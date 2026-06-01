import Foundation

// MARK: - Trip

struct Trip: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var destinations: [String]
    var startDate: Date
    var endDate: Date?
    var status: TripStatus
    var emoji: String

    init(id: UUID = UUID(), name: String, destinations: [String], startDate: Date, endDate: Date? = nil, status: TripStatus, emoji: String) {
        self.id = id
        self.name = name
        self.destinations = destinations
        self.startDate = startDate
        self.endDate = endDate
        self.status = status
        self.emoji = emoji
    }

    enum TripStatus: String, Codable {
        case planned = "Planned"
        case active  = "Active"
        case completed = "Completed"
    }
}

extension Trip {
    static let samples: [Trip] = [
        Trip(
            name: "Wine & Monasteries",
            destinations: ["Cricova", "Orheiul Vechi", "Saharna"],
            startDate: Calendar.current.date(byAdding: .day, value: 7, to: Date())!,
            endDate:   Calendar.current.date(byAdding: .day, value: 10, to: Date()),
            status: .planned,
            emoji: "wine"
        ),
        Trip(
            name: "Chișinău City Break",
            destinations: ["Chișinău", "Mileștii Mici"],
            startDate: Calendar.current.date(byAdding: .day, value: -30, to: Date())!,
            endDate:   Calendar.current.date(byAdding: .day, value: -27, to: Date()),
            status: .completed,
            emoji: "museum"
        )
    ]
}

// MARK: - Place

struct Place: Identifiable {
    let id = UUID()
    let name: String
    let type: PlaceType
    let latitude: Double
    let longitude: Double
    let description: String

    enum PlaceType: String {
        case museum     = "Museum"
        case theatre    = "Theatre"
        case monument   = "Monument"
        case church     = "Church"
        case park       = "Park"
        case winery     = "Winery"
        case restaurant = "Restaurant"

        var icon: String {
            switch self {
            case .museum:      return "building.columns.fill"
            case .theatre:     return "theatermasks.fill"
            case .monument:    return "staroflife.fill"
            case .church:      return "building.fill"
            case .park:        return "leaf.fill"
            case .winery:      return "wineglass.fill"
            case .restaurant:  return "fork.knife"
            }
        }

    }
}

extension Place {
    static let chisinauPlaces: [Place] = [
        Place(name: "National Museum of History", type: .museum,
              latitude: 47.0228, longitude: 28.8323,
              description: "Moldova's main historical museum with artifacts spanning millennia."),
        Place(name: "National Theatre Mihai Eminescu", type: .theatre,
              latitude: 47.0247, longitude: 28.8318,
              description: "Moldova's premier theatre, named after the national poet."),
        Place(name: "Triumphal Arch", type: .monument,
              latitude: 47.0245, longitude: 28.8320,
              description: "Iconic 19th-century arch in Cathedral Park."),
        Place(name: "Stephen the Great Monument", type: .monument,
              latitude: 47.0255, longitude: 28.8334,
              description: "Bronze statue of Moldova's greatest medieval ruler."),
        Place(name: "National Museum of Fine Arts", type: .museum,
              latitude: 47.0231, longitude: 28.8356,
              description: "European and Moldovan paintings across three centuries."),
        Place(name: "Opera and Ballet Theatre", type: .theatre,
              latitude: 47.0202, longitude: 28.8379,
              description: "Moldova's premier Opera House, built in 1957."),
        Place(name: "Pushkin Museum", type: .museum,
              latitude: 47.0245, longitude: 28.8371,
              description: "House where Alexander Pushkin lived during his Moldovan exile."),
        Place(name: "Cathedral Park", type: .park,
              latitude: 47.0243, longitude: 28.8315,
              description: "Central green oasis with the Metropolitan Cathedral."),
        Place(name: "Ethnographic & Natural History Museum", type: .museum,
              latitude: 47.0226, longitude: 28.8289,
              description: "Natural history, dinosaur fossils, and Moldovan ethnography."),
        Place(name: "Nativity Cathedral", type: .church,
              latitude: 47.0240, longitude: 28.8319,
              description: "The Metropolitan Cathedral of Chișinău, built in 1836."),
        Place(name: "Rîșcani Park", type: .park,
              latitude: 47.0321, longitude: 28.8398,
              description: "Large urban park in the northern part of Chișinău."),
        Place(name: "Chateau Vartely", type: .winery,
              latitude: 47.3786, longitude: 28.8212,
              description: "Award-winning winery near Orhei with vineyard tours."),

        // Restaurants
        Place(name: "La Taifas", type: .restaurant,
              latitude: 47.0257, longitude: 28.8352,
              description: "Traditional Moldovan cuisine in a cozy folk-inspired setting."),
        Place(name: "Vatra Neamului", type: .restaurant,
              latitude: 47.0219, longitude: 28.8301,
              description: "Rustic restaurant serving authentic mămăligă, sarmale, and zeamă."),
        Place(name: "Smokehouse", type: .restaurant,
              latitude: 47.0238, longitude: 28.8412,
              description: "Popular BBQ spot with a wide selection of grilled meats."),
        Place(name: "Andy's Pizza", type: .restaurant,
              latitude: 47.0262, longitude: 28.8330,
              description: "Moldova's beloved pizza chain — a local institution since 1999."),
        Place(name: "Propaganda", type: .restaurant,
              latitude: 47.0244, longitude: 28.8368,
              description: "Trendy bar-restaurant with creative cocktails and international dishes."),
        Place(name: "Tucano Coffee", type: .restaurant,
              latitude: 47.0250, longitude: 28.8345,
              description: "Popular café chain serving specialty coffee and light bites.")
    ]
}
