import SwiftUI

/// The app icon: an F made of bars, like the bar that shows the remaining time.
struct AppIcon: View {
    let size: CGFloat
    var body: some View {
        let unit = size / 1024
        ZStack {
            RoundedRectangle(cornerRadius: 186 * unit, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.24, green: 0.62, blue: 1), Color(red: 0, green: 0.42, blue: 0.94)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: 824 * unit, height: 824 * unit)
            bar(.white, x: 330, y: 270, width: 120, height: 484, unit)
            bar(.white, x: 330, y: 270, width: 384, height: 120, unit)
            bar(.white.opacity(0.7), x: 490, y: 456, width: 164, height: 120, unit)
        }
        .frame(width: size, height: size)
    }

    private func bar(_ color: Color, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, _ unit: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 40 * unit, style: .continuous).fill(color).frame(width: width * unit, height: height * unit)
            .position(x: (x + width / 2) * unit, y: (y + height / 2) * unit)
    }
}
