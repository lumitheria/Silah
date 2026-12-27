import Foundation

/// نوع الانتظار: ينادونها بالاسم ولا برقم الدور
enum WaitType: String, CaseIterable, Identifiable {
    case name
    case number

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name:   return "اسم"
        case .number: return "رقم الدور"
        }
    }
}
