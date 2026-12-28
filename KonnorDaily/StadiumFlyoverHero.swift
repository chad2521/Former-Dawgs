import SwiftUI
import UIKit

/// Static maroon-and-white Home header. Replaces the animated satellite flyover
/// of Dudy Noble Field. Sized by its content and laid out inside the safe area,
/// so it stays clear of the vertical status bar and controls on iPhone Duo.
///
/// The name `StadiumFlyoverHero` is kept so the Xcode project file (which has
/// unrelated uncommitted edits) does not need to change.
struct StadiumFlyoverHero: View {
    /// Unused. Kept so existing call sites keep compiling.
    var height: CGFloat = 0
    var tonightLiveCount: Int = 0
    var activeTodayCount: Int = 0

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 18) {
                titleBlock
                Spacer(minLength: 12)
                scriptLogo(height: 64)
            }
            // Narrow windows (Duo outer display, Split View): tuck a small logo
            // into the top-trailing corner so the title keeps the full width.
            titleBlock
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .topTrailing) {
                    scriptLogo(height: 30)
                }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("HAIL STATE")
                .font(.caption.weight(.heavy))
                .tracking(3)
                .foregroundStyle(.white.opacity(0.78))

            Text("Former Dawgs")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(alignment: .center, spacing: 5) {
                scriptLogo(height: 34)
                Text("to the Show")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("State to the Show")

            if activeTodayCount > 0 || tonightLiveCount > 0 {
                HStack(spacing: 8) {
                    if activeTodayCount > 0 {
                        chip("\(activeTodayCount) active today", systemImage: "calendar")
                    }
                    if tonightLiveCount > 0 {
                        chip("\(tonightLiveCount) LIVE", systemImage: "dot.radiowaves.left.and.right")
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.50, green: 0.06, blue: 0.15),
                    Color.msMaroon,
                    Color(red: 0.24, green: 0.02, blue: 0.07)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            // Soft highlight so the flat maroon doesn't look dull.
            RadialGradient(
                colors: [Color.white.opacity(0.14), Color.clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 320
            )
        }
    }

    /// The official Mississippi State script logo, the same artwork the other
    /// tabs show. Drawn in its own colors, not recolored.
    @ViewBuilder
    private func scriptLogo(height: CGFloat) -> some View {
        Image("StateScriptLogo")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .padding(.horizontal, max(6, height * 0.16))
            .padding(.vertical, max(3, height * 0.12))
            .background(
                RoundedRectangle(cornerRadius: max(8, height * 0.28), style: .continuous)
                    .fill(Color.white)
            )
            .accessibilityHidden(true)
    }

    /// The bundled script PNG has a lot of transparent padding, which makes the
    /// logo look tiny and faint inside its frame. Crop to the visible artwork.
    private static let scriptImage: UIImage? = {
        let url = Bundle.main.url(forResource: "state_script", withExtension: "png")
            ?? Bundle.main.url(forResource: "state_script", withExtension: "png", subdirectory: "Resources")
        guard let image = url.flatMap({ UIImage(contentsOfFile: $0.path) }) else { return nil }
        return image.croppedToVisibleContent() ?? image
    }()

    private func chip(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.16), in: Capsule())
            .foregroundStyle(.white)
    }

    private var accessibilityText: String {
        var parts = ["Former Dawgs. Hail State. State to the Show."]
        if activeTodayCount > 0 { parts.append("\(activeTodayCount) active today.") }
        if tonightLiveCount > 0 { parts.append("\(tonightLiveCount) live now.") }
        return parts.joined(separator: " ")
    }
}

private extension UIImage {
    /// Returns a copy trimmed to the non-transparent pixels, or nil if it can't be computed.
    func croppedToVisibleContent(alphaThreshold: UInt8 = 12) -> UIImage? {
        guard let cg = cgImage else { return nil }
        let width = cg.width, height = cg.height
        guard width > 0, height > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height)
        guard let ctx = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
        ) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * width + x] > alphaThreshold {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let rect = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        guard let cropped = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cropped, scale: scale, orientation: imageOrientation)
    }
}
