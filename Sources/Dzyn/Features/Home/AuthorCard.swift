import SwiftUI

struct AuthorCard: View {
    var body: some View {
        HStack(spacing: 16) {
            Monogram()
            VStack(alignment: .leading, spacing: 3) {
                Text("Made by \(Credits.author)")
                    .font(.title3.weight(.semibold))
                Text("Dzyn is open source. Ideas, issues and pull requests are welcome.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            ProfileLink(title: "GitHub", handle: "@polodarb", destination: Credits.github)
            ProfileLink(title: "X", handle: "@polodarb", destination: Credits.x)
        }
        .padding(16)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.separator.opacity(0.6)))
    }
}

private struct Monogram: View {
    var body: some View {
        Text("DK")
            .font(.system(size: 19, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 52, height: 52)
            .background(
                LinearGradient(colors: [Color(white: 0.22), Color(white: 0.04)], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.12)))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
            .accessibilityHidden(true)
    }
}

private struct ProfileLink: View {
    let title: String
    let handle: String
    let destination: URL

    var body: some View {
        Link(destination: destination) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).fontWeight(.semibold)
                    Text(handle).font(.caption).foregroundStyle(.secondary)
                }
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .help("Open \(title) \(handle)")
    }
}
