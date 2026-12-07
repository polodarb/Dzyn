import SwiftUI

struct HomeView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DemoView(key: model.key).id(model.key)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.key.invitation).font(.title2.weight(.bold))
                    Text(model.key.gesture).foregroundStyle(.secondary)
                }
                Facts()
                AuthorCard()
            }
            .padding(24)
        }
    }
}

private struct Facts: View {
    private static var model: AttributedString {
        var link = AttributedString("Model")
        link.link = Credits.engine
        return link + AttributedString(" en-ru-uk by dkaraush, 36.5 MB.")
    }

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 28) {
            GridRow {
                Fact(symbol: "lock", title: "Stays on this Mac",
                     detail: Text("Audio and text are never sent anywhere."))
                Fact(symbol: "chevron.left.forwardslash.chevron.right", title: "Fully open source",
                     detail: Text("GPL-3.0-or-later. Read it, change it, build it."))
                Fact(symbol: "waveform", title: "tinyasr",
                     detail: Text(Self.model))
            }
        }
    }
}

private struct Fact: View {
    let symbol: String
    let title: String
    let detail: Text

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.semibold)
                detail.foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
