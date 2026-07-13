import SwiftUI
import UIKit

enum HeliumTheme {
    // Chromium surfaces sampled from Helium 0.14's default grayscale theme.
    static let window = adaptive(light: 0.945, dark: 0.082)
    static let sidebar = adaptive(light: 0.918, dark: 0.118)
    static let toolbar = adaptive(light: 0.945, dark: 0.082)
    static let field = adaptive(light: 1.0, dark: 0.253)
    static let content = adaptive(light: 0.985, dark: 0.225)
    static let raised = adaptive(light: 0.973, dark: 0.139)
    static let menu = adaptive(light: 0.984, dark: 0.139)
    static let menuHover = adaptive(light: 0.902, dark: 0.237)
    static let selected = adaptive(light: 0.855, dark: 0.286)
    static let tile = adaptive(light: 0.898, dark: 0.357)
    static let primaryText = adaptive(light: 0.105, dark: 0.925)
    static let secondaryText = adaptive(light: 0.35, dark: 0.675)
    static let tertiaryText = adaptive(light: 0.49, dark: 0.50)
    static let border = adaptive(light: 0.73, dark: 0.295)
    static let subtleBorder = adaptive(light: 0.82, dark: 0.205)
    static let accent = Color(red: 0.45, green: 0.38, blue: 0.96)
    static let focus = Color(red: 0.82, green: 0.53, blue: 0.54)
    static let shield = Color(red: 0.83, green: 0.13, blue: 0.16)
    static let shieldAccent = Color(red: 0.49, green: 0.64, blue: 0.95)

    private static func adaptive(light: CGFloat, dark: CGFloat) -> Color {
        Color(uiColor: UIColor { traits in
            let component = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: component, green: component, blue: component, alpha: 1)
        })
    }
}
