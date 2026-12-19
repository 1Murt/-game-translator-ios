import Foundation
import NaturalLanguage

// MARK: - اللغات

struct SourceLanguage: Identifiable, Hashable {
    let code: String          // رمز خدمة الترجمة
    let label: String         // الاسم بالعربية
    let ocrCode: String       // رمز Vision OCR

    var id: String { code }

    static let auto = SourceLanguage(code: "auto", label: "اكتشاف تلقائي", ocrCode: "en-US")

    static let all: [SourceLanguage] = [
        .auto,
        SourceLanguage(code: "en", label: "الإنجليزية", ocrCode: "en-US"),
        SourceLanguage(code: "ja", label: "اليابانية", ocrCode: "ja-JP"),
        SourceLanguage(code: "ko", label: "الكورية", ocrCode: "ko-KR"),
        SourceLanguage(code: "zh-CN", label: "الصينية المبسطة", ocrCode: "zh-Hans"),
        SourceLanguage(code: "zh-TW", label: "الصينية التقليدية", ocrCode: "zh-Hant"),
        SourceLanguage(code: "es", label: "الإسبانية", ocrCode: "es-ES"),
        SourceLanguage(code: "fr", label: "الفرنسية", ocrCode: "fr-FR"),
        SourceLanguage(code: "de", label: "الألمانية", ocrCode: "de-DE"),
        SourceLanguage(code: "ru", label: "الروسية", ocrCode: "ru-RU"),
        SourceLanguage(code: "pt", label: "البرتغالية", ocrCode: "pt-BR"),
        SourceLanguage(code: "it", label: "الإيطالية", ocrCode: "it-IT"),
        SourceLanguage(code: "tr", label: "التركية", ocrCode: "tr-TR"),
        SourceLanguage(code: "id", label: "الإندونيسية", ocrCode: "id-ID"),
        SourceLanguage(code: "vi", label: "الفيتنامية", ocrCode: "vi-VN"),
        SourceLanguage(code: "th", label: "التايلاندية", ocrCode: "th-TH"),
    ]

    static func byCode(_ code: String) -> SourceLanguage {
        all.first { $0.code == code } ?? .auto
    }
}

// MARK: - البيانات

struct GameProfile: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var sourceLanguageCode: String = "en"
    var urlScheme: String = ""
    var notes: String = ""
    var createdAt: Date = Date()
}

struct GlossaryTerm: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var source: String
    var arabic: String
}

struct TranslationRecord: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var gameName: String
    var sourceLanguageCode: String
    var sourceText: String
    var arabicText: String
    var date: Date = Date()
}

private struct StoreData: Codable {
    var games: [GameProfile] = []
    var glossary: [GlossaryTerm] = []
    var history: [TranslationRecord] = []
}

@MainActor
final class LauncherStore: ObservableObject {
    @Published private(set) var games: [GameProfile] = []
    @Published private(set) var glossary: [GlossaryTerm] = []
    @Published private(set) var history: [TranslationRecord] = []

    private var fileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("game-translator-launcher.json")
    }

    init() {
        load()
        if games.isEmpty {
            games = [
                GameProfile(name: "Genshin Impact", sourceLanguageCode: "en"),
                GameProfile(name: "Honkai: Star Rail", sourceLanguageCode: "en"),
                GameProfile(name: "Wuthering Waves", sourceLanguageCode: "en"),
            ]
            persist()
        }
    }

    func addGame(_ game: GameProfile) {
        games.append(game)
        persist()
    }

    func updateGame(_ game: GameProfile) {
        guard let index = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[index] = game
        persist()
    }

    func deleteGame(_ game: GameProfile) {
        games.removeAll { $0.id == game.id }
        persist()
    }

    func addTerm(_ term: GlossaryTerm) {
        glossary.append(term)
        persist()
    }

    func deleteTerm(_ term: GlossaryTerm) {
        glossary.removeAll { $0.id == term.id }
        persist()
    }

    func addRecord(_ record: TranslationRecord) {
        history.insert(record, at: 0)
        if history.count > 200 {
            history = Array(history.prefix(200))
        }
        persist()
    }

    func deleteRecord(_ record: TranslationRecord) {
        history.removeAll { $0.id == record.id }
        persist()
    }

    func clearHistory() {
        history = []
        persist()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode(StoreData.self, from: data) {
            games = decoded.games
            glossary = decoded.glossary
            history = decoded.history
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(StoreData(games: games, glossary: glossary, history: history)) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }
}

// MARK: - الترجمة

enum TranslationError: LocalizedError {
    case emptyText
    case service(String)
    case network

    var errorDescription: String? {
        switch self {
        case .emptyText:
            return "أدخل نصاً أو ارفع لقطة شاشة أولاً."
        case .service(let message):
            return message
        case .network:
            return "تعذّر الاتصال بخدمة الترجمة. تحقق من الإنترنت وحاول مجدداً."
        }
    }
}

struct TranslationService {
    /// ترجمة سطر بسطر حتى تبقى حوارات اللعبة مرتبة، مع تطبيق المسرد.
    func translate(
        text: String,
        from language: SourceLanguage,
        glossary: [GlossaryTerm]
    ) async throws -> String {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { throw TranslationError.emptyText }

        var results: [String] = []
        for line in lines {
            let (prepared, replacements) = applyGlossary(to: line, glossary: glossary)
            var translated = try await translateLine(prepared, from: language)
            for (token, arabic) in replacements {
                translated = translated.replacingOccurrences(of: token, with: arabic)
            }
            results.append(translated)
        }
        return results.joined(separator: "\n")
    }

    private func applyGlossary(
        to line: String,
        glossary: [GlossaryTerm]
    ) -> (String, [(String, String)]) {
        var prepared = line
        var replacements: [(String, String)] = []
        for (index, term) in glossary.enumerated() where !term.source.isEmpty {
            if prepared.localizedCaseInsensitiveContains(term.source) {
                let token = "⟦\(index + 1)⟧"
                prepared = prepared.replacingOccurrences(
                    of: term.source,
                    with: token,
                    options: .caseInsensitive
                )
                replacements.append((token, term.arabic))
            }
        }
        return (prepared, replacements)
    }

    private func translateLine(_ line: String, from language: SourceLanguage) async throws -> String {
        let sourceCode = language.code == "auto" ? detectLanguage(of: line) : language.code

        var components = URLComponents(string: "https://api.mymemory.translated.net/get")!
        components.queryItems = [
            URLQueryItem(name: "q", value: line),
            URLQueryItem(name: "langpair", value: "\(sourceCode)|ar"),
        ]
        guard let url = components.url else { throw TranslationError.network }

        let data: Data
        do {
            let (responseData, _) = try await URLSession.shared.data(from: url)
            data = responseData
        } catch {
            throw TranslationError.network
        }

        struct Response: Decodable {
            struct ResponseData: Decodable {
                let translatedText: String
            }
            let responseData: ResponseData
            let responseStatus: Int?
            let responseDetails: String?
        }

        guard let decoded = try? JSONDecoder().decode(Response.self, from: data) else {
            throw TranslationError.service("وصل رد غير متوقع من خدمة الترجمة.")
        }
        let translated = decoded.responseData.translatedText
        if translated.uppercased().contains("MYMEMORY WARNING")
            || translated.uppercased().contains("QUERY LENGTH LIMIT")
            || translated.uppercased().contains("INVALID") {
            throw TranslationError.service(
                "بلغت حد الترجمة المجانية اليومي أو النص طويل جداً. قسّم النص وحاول لاحقاً، أو أضف مفتاح ترجمة مدفوعاً في نسخة قادمة."
            )
        }
        return translated
    }

    private func detectLanguage(of text: String) -> String {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let dominant = recognizer.dominantLanguage else { return "en" }
        switch dominant {
        case .simplifiedChinese: return "zh-CN"
        case .traditionalChinese: return "zh-TW"
        default: return dominant.rawValue
        }
    }
}
