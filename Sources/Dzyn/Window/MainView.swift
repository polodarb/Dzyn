import SwiftUI

struct MainView: View {
    static let windowID = "main"

    @Bindable var model: AppModel

    var body: some View {
        NavigationSplitView {
            Sidebar(model: model)
                .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 280)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
                .navigationTitle(model.page.title)
        }
        .frame(minWidth: 860, minHeight: 700)
        .task {
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch model.page {
        case .home: HomeView(model: model)
        case .history: HistoryView(model: model, history: model.history)
        case .settings: SettingsView(model: model, history: model.history)
        }
    }
}

private struct Sidebar: View {
    @Bindable var model: AppModel

    var body: some View {
        List(Page.allCases, selection: selection) { page in
            Label(page.title, systemImage: page.symbol)
        }
        .safeAreaInset(edge: .bottom) {
            StatusLine(problem: model.problem)
        }
    }

    private var selection: Binding<Page?> {
        Binding(get: { model.page }, set: { if let page = $0 { model.page = page } })
    }
}

private struct StatusLine: View {
    let problem: String?

    var body: some View {
        Label {
            Text(problem ?? "Ready to dictate")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "circle.fill")
                .font(.system(size: 7))
                .foregroundStyle(problem == nil ? .green : .orange)
        }
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
