import Foundation
import UIKit
import Vision

enum OCRError: LocalizedError {
    case invalidImage
    case noText
    case failed

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "تعذّرت قراءة الصورة المختارة."
        case .noText:
            return "لم يُعثر على نص واضح في اللقطة. جرّب لقطة أقرب وأوضح."
        case .failed:
            return "فشلت قراءة النص من اللقطة."
        }
    }
}

struct OCRService {
    /// قراءة نص لقطة الشاشة على الجهاز باستخدام Vision، مرتباً من الأعلى إلى الأسفل.
    func recognizeText(in image: UIImage, language: SourceLanguage) async throws -> String {
        guard let cgImage = image.cgImage else { throw OCRError.invalidImage }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if error != nil {
                    continuation.resume(throwing: OCRError.failed)
                    return
                }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let sorted = observations.sorted {
                    $0.boundingBox.origin.y > $1.boundingBox.origin.y
                }
                let lines = sorted.compactMap { $0.topCandidates(1).first?.string }
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                if lines.isEmpty {
                    continuation.resume(throwing: OCRError.noText)
                } else {
                    continuation.resume(returning: lines.joined(separator: "\n"))
                }
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            if language.code == "auto" {
                request.recognitionLanguages = ["en-US", "ja-JP", "ko-KR", "zh-Hans", "zh-Hant"]
            } else {
                request.recognitionLanguages = [language.ocrCode, "en-US"]
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(throwing: OCRError.failed)
                }
            }
        }
    }
}
