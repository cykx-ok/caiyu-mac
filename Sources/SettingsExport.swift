import Foundation
import UniformTypeIdentifiers

/// 在打开存储面板前拍下快照，避免采样刷新或恢复备份改变待写入的字节。
enum SettingsExport {
    case activity, activityOriginal, pondBackup, pondOriginal

    var filename: String {
        switch self {
        case .activity: return "菜鱼活动与网络汇总"
        case .activityOriginal: return "菜鱼活动与网络原始存档.dat"
        case .pondBackup: return "菜鱼键盘记录备份"
        case .pondOriginal: return "菜鱼键盘记录原始存档.dat"
        }
    }

    var contentType: UTType {
        switch self {
        case .activity, .pondBackup: return .json
        case .activityOriginal, .pondOriginal: return .data
        }
    }

    func document(from model: Monitor) throws -> PondArchiveDocument {
        let data: Data?
        switch self {
        case .activity:
            guard model.activityStorageIssue == nil else { throw CocoaError(.fileReadCorruptFile) }
            var snapshot = model.activity
            snapshot.trim(model.activityDate)
            guard !snapshot.days.isEmpty else { throw CocoaError(.fileNoSuchFile) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            data = try encoder.encode(snapshot)
        case .activityOriginal: data = model.activityRecoveryArchive
        case .pondBackup: data = model.pond.backupData
        case .pondOriginal: data = model.pond.recoveryArchive
        }
        guard let data else { throw CocoaError(.fileNoSuchFile) }
        return PondArchiveDocument(data: data)
    }

    static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? CocoaError)?.code == .userCancelled ||
            (error as? URLError)?.code == .cancelled
    }

    static func message(for result: Result<URL, Error>) -> String {
        switch result {
        case .success(let url): return "已导出：\(url.lastPathComponent)"
        case .failure(let error): return isCancellation(error) ? "" : "导出失败：\(error.localizedDescription)"
        }
    }
}
