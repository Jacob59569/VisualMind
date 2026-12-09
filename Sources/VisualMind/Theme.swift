import SwiftUI

/// Светлая палитра приложения
enum Theme {
    static let sidebarBG      = Color(red: 0.973, green: 0.969, blue: 0.957) // #F8F7F4
    static let pageBG         = Color.white
    static let divider        = Color.black.opacity(0.07)
    static let textPrimary    = Color(red: 0.20, green: 0.19, blue: 0.17)  // #33302C
    static let textSecondary  = Color(red: 0.47, green: 0.46, blue: 0.43)
    static let textTertiary   = Color(red: 0.65, green: 0.64, blue: 0.61)
    static let hover          = Color.black.opacity(0.04)
    static let selected       = Color.black.opacity(0.06)
    static let accent         = Color(red: 0.95, green: 0.68, blue: 0.20)  // звезда «Избранное»
    static let searchBG       = Color.white
}
