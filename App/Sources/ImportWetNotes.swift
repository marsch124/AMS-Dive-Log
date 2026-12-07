import Foundation
import Vision
import DiveCore

/// Text recognition on the device (Vision, accurate, no network), then the rule in Core finds the numbers.
enum ImportWetNotesReader {
    static func recognise(_ picture: Data) async -> [String] {
        await Task.detached(priority: .userInitiated) { () -> [String] in
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            // Numbers and handwriting: guessing words would turn "32,4m" into something else.
            request.usesLanguageCorrection = false
            let handler = VNImageRequestHandler(data: picture, options: [:])
            do { try handler.perform([request]) } catch { return [] }
            let found = (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }   // top of the page first
            return found.compactMap { $0.topCandidates(1).first?.string }
        }.value
    }
}
