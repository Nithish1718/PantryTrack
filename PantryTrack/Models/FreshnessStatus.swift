enum FreshnessStatus: String, CaseIterable, Identifiable {
    case fresh = "Fresh"
    case expiringSoon = "Expiring soon"
    case expired = "Expired"

    var id: Self { self }

    init(daysRemaining: Int) {
        switch daysRemaining {
        case ..<0: self = .expired
        case 0...3: self = .expiringSoon
        default: self = .fresh
        }
    }

    static func expiryDescription(daysRemaining days: Int) -> String {
        switch days {
        case ...(-2): return "Expired \(-days) days ago"
        case -1: return "Expired yesterday"
        case 0: return "Expires today"
        case 1: return "Expires tomorrow"
        default: return "Expires in \(days) days"
        }
    }
}
