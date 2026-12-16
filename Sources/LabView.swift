import SwiftUI

enum LabTool: String, CaseIterable {
    case wifi = "Wi‑Fi"
    case windows = "窗口"
    case screenshot = "截图"

    var title: String {
        switch self {
        case .wifi: return "Wi‑Fi 实验室"
        case .windows: return "窗口切换"
        case .screenshot: return "截图工作台"
        }
    }

    var subtitle: String {
        switch self {
        case .wifi: return "信号实测 · 不读热点名称"
        case .windows: return "搜索、切换、并排、临时收起"
        case .screenshot: return "区域截图 · 钉到桌面 · 本机 OCR"
        }
    }
}

/// 每个实验室工具现在都是顶部一级页面，不再共用二级分段菜单。
struct LabToolPage: View {
    @ObservedObject var model: Monitor
    let tool: LabTool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(tool.title).font(.system(size: 18, weight: .bold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Text(tool.subtitle).font(.system(size: 11)).foregroundColor(model.muted)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    switch tool {
                    case .wifi:
                        WiFiLabView(model: model, active: isActive)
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
            .id(tool)
        }
        .font(.system(size: 14))
        .accessibilityIdentifier("lab.page")
    }

    private var isActive: Bool {
        model.popoverVisible && model.page == AppPage.forLabTool(tool)
    }
}