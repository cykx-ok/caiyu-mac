import Foundation
import Vision

/// Read-only OCR for the application's own synthetic snapshots. Never reads the desktop or window server.
/// Usage: swift tools/pond-snapshot-text.swift build/pond-qa/*.png
let inputs = CommandLine.arguments.dropFirst()
guard !inputs.isEmpty else {
    FileHandle.standardError.write(Data("Pass one or more generated PNG paths.\n".utf8))
    exit(2)
}

do {
    for path in inputs {
        let url = URL(fileURLWithPath: path)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        try VNImageRequestHandler(url: url).perform([request])
        let lines = (request.results ?? []).compactMap { item -> (CGRect, String)? in
            item.topCandidates(1).first.map { (item.boundingBox, $0.string) }
        }.sorted { $0.0.midY > $1.0.midY }
        print("[\(url.lastPathComponent)] \(lines.count) recognized blocks")
        for (rect, text) in lines {
            print(String(format: "x%.2f y%.2f w%.2f h%.2f", rect.minX, rect.midY, rect.width, rect.height), text)
        }
        guard !lines.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
    }
} catch {
    FileHandle.standardError.write(Data("Snapshot OCR: \(error.localizedDescription)\n".utf8))
    exit(1)
}
