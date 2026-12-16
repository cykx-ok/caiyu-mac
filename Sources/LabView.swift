import SwiftUI

enum LabTool: String, CaseIterable {
    case wifi = "Wi‑Fi"
    case windows = "窗口"
    case screenshot = "截图"
}

struct LabView: View {
    @ObservedObject var model: Monitor

    private var tool: Binding<LabTool> {
        Binding(get: { model.labTool }, set: { model.labTool = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("实验室").font(.system(size: 18, weight: .bold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Text("按需操作 · 不自动读取").font(.system(size: 11)).foregroundColor(model.muted)
            }
            CaiyuSegmented(model: model, options: LabTool.allCases.map { ($0.rawValue, $0) },
                           selection: tool, labelSize: 14)
                .accessibilityLabel("实验室工具")
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    switch model.labTool {
                    case .wifi:
                        WiFiLabView(model: model, active: isActive(.wifi))
                    case .windows:
                        WindowLabView(model: model)
                    case .screenshot:
                        ScreenshotLabView(model: model)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 2).padding(.bottom, 5)
            }
            .scrollIndicators(.visible)
            .id(model.labTool)
        }
        .font(.system(size: 14))
        .accessibilityIdentifier("lab.page")
    }

    private func isActive(_ item: LabTool) -> Bool {
        model.popoverVisible && model.page == AppPage.lab && model.labTool == item
    }
}
