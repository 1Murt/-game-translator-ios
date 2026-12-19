import PhotosUI
import SwiftUI
import UIKit

struct ContentView: View {
    var body: some View {
        TabView {
            LibraryView()
                .tabItem { Label("الألعاب", systemImage: "gamecontroller.fill") }
            TranslateView()
                .tabItem { Label("الترجمة", systemImage: "character.bubble.fill") }
            GlossaryView()
                .tabItem { Label("المسرد", systemImage: "text.book.closed.fill") }
            HistoryView()
                .tabItem { Label("السجل", systemImage: "clock.arrow.circlepath") }
            AboutView()
                .tabItem { Label("حول IPA", systemImage: "info.circle.fill") }
        }
    }
}

// MARK: - مكتبة الألعاب

struct LibraryView: View {
    @EnvironmentObject private var store: LauncherStore
    @Environment(\.openURL) private var openURL
    @State private var showingAdd = false
    @State private var editingGame: GameProfile?
    @State private var launchMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("لانشر تعريب الألعاب")
                            .font(.title3)
                            .fontWeight(.bold)
                        Text("اختر لعبة، شغّلها، ثم التقط صورة للشاشة وارجع هنا لترجمتها إلى العربية. iOS لا يسمح لأي تطبيق بتعديل ملفات لعبة أخرى أو الرسم فوقها، لذلك يعمل هذا اللانشر بجانب اللعبة لا داخلها.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section(header: Text("ألعابي")) {
                    ForEach(store.games) { game in
                        HStack(spacing: 12) {
                            Image(systemName: "gamecontroller.fill")
                                .font(.title2)
                                .foregroundColor(.accentColor)
                                .frame(width: 40, height: 40)
                                .background(Color(.tertiarySystemGroupedBackground))
                                .cornerRadius(10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(game.name)
                                    .fontWeight(.semibold)
                                Text("لغة اللعبة: \(SourceLanguage.byCode(game.sourceLanguageCode).label) ← العربية")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button {
                                launch(game)
                            } label: {
                                Label("تشغيل", systemImage: "play.fill")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { editingGame = game }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.deleteGame(game)
                            } label: {
                                Label("حذف", systemImage: "trash")
                            }
                            Button {
                                editingGame = game
                            } label: {
                                Label("تعديل", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("تعريب الألعاب")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("إضافة لعبة")
                }
            }
            .sheet(isPresented: $showingAdd) {
                GameFormView(existing: nil)
                    .environmentObject(store)
            }
            .sheet(item: $editingGame) { game in
                GameFormView(existing: game)
                    .environmentObject(store)
            }
            .alert("تشغيل اللعبة", isPresented: Binding(
                get: { launchMessage != nil },
                set: { if !$0 { launchMessage = nil } }
            )) {
                Button("حسناً", role: .cancel) { launchMessage = nil }
            } message: {
                Text(launchMessage ?? "")
            }
        }
    }

    private func launch(_ game: GameProfile) {
        let scheme = game.urlScheme.trimmingCharacters(in: .whitespaces)
        guard !scheme.isEmpty,
              let url = URL(string: scheme.contains("://") ? scheme : "\(scheme)://") else {
            launchMessage = "شغّل \(game.name) يدوياً من الشاشة الرئيسية، والعب، وعند الحاجة التقط صورة للشاشة وارجع إلى تبويب الترجمة. يمكنك إضافة رابط تشغيل اللعبة من تعديل اللعبة إن عرفته."
            return
        }
        openURL(url) { accepted in
            if !accepted {
                launchMessage = "تعذّر فتح اللعبة بهذا الرابط. شغّلها يدوياً، أو صحّح رابط التشغيل في تعديل اللعبة."
            }
        }
    }
}

struct GameFormView: View {
    @EnvironmentObject private var store: LauncherStore
    @Environment(\.dismiss) private var dismiss

    private let existing: GameProfile?
    @State private var name: String
    @State private var languageCode: String
    @State private var urlScheme: String
    @State private var notes: String

    init(existing: GameProfile?) {
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
        _languageCode = State(initialValue: existing?.sourceLanguageCode ?? "en")
        _urlScheme = State(initialValue: existing?.urlScheme ?? "")
        _notes = State(initialValue: existing?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("اللعبة")) {
                    TextField("اسم اللعبة", text: $name)
                    Picker("لغة اللعبة", selection: $languageCode) {
                        ForEach(SourceLanguage.all) { language in
                            Text(language.label).tag(language.code)
                        }
                    }
                }
                Section(
                    header: Text("رابط التشغيل (اختياري)"),
                    footer: Text("إن عرفت رابط فتح اللعبة اكتبه هنا، مثل genshinimpact:// وإلا اتركه فارغاً وشغّل اللعبة يدوياً.")
                ) {
                    TextField("مثال: genshinimpact://", text: $urlScheme)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                Section(header: Text("ملاحظات")) {
                    TextField("ملاحظة اختيارية", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(existing == nil ? "إضافة لعبة" : "تعديل اللعبة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func save() {
        var game = existing ?? GameProfile(name: "")
        game.name = name.trimmingCharacters(in: .whitespaces)
        game.sourceLanguageCode = languageCode
        game.urlScheme = urlScheme.trimmingCharacters(in: .whitespaces)
        game.notes = notes.trimmingCharacters(in: .whitespaces)
        if existing == nil {
            store.addGame(game)
        } else {
            store.updateGame(game)
        }
        dismiss()
    }
}

// MARK: - الترجمة

struct TranslateView: View {
    @EnvironmentObject private var store: LauncherStore

    @State private var selectedGameId: UUID?
    @State private var languageCode = "auto"
    @State private var sourceText = ""
    @State private var arabicText = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @State private var isWorking = false
    @State private var statusMessage: String?

    private var selectedGame: GameProfile? {
        store.games.first { $0.id == selectedGameId } ?? store.games.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("اللعبة واللغة")) {
                    if !store.games.isEmpty {
                        Picker("اللعبة", selection: Binding(
                            get: { selectedGame?.id },
                            set: { newValue in
                                selectedGameId = newValue
                                if let game = store.games.first(where: { $0.id == newValue }) {
                                    languageCode = game.sourceLanguageCode
                                }
                            }
                        )) {
                            ForEach(store.games) { game in
                                Text(game.name).tag(Optional(game.id))
                            }
                        }
                    }
                    Picker("من لغة", selection: $languageCode) {
                        ForEach(SourceLanguage.all) { language in
                            Text(language.label).tag(language.code)
                        }
                    }
                    Text("إلى: العربية")
                        .foregroundColor(.secondary)
                }

                Section(header: Text("لقطة شاشة من اللعبة")) {
                    PhotosPicker(selection: $pickedItem, matching: .images) {
                        Label("اختر لقطة شاشة", systemImage: "photo.on.rectangle.angled")
                    }
                    if let pickedImage {
                        Image(uiImage: pickedImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .cornerRadius(12)
                    }
                    Button {
                        Task { await readScreenshot() }
                    } label: {
                        Label("اقرأ النص من اللقطة", systemImage: "text.viewfinder")
                    }
                    .disabled(pickedImage == nil || isWorking)
                }

                Section(header: Text("النص الأصلي")) {
                    TextEditor(text: $sourceText)
                        .frame(minHeight: 110)
                    HStack {
                        Button {
                            if let clipboard = UIPasteboard.general.string {
                                sourceText = clipboard
                                statusMessage = "لُصق النص من الحافظة."
                            } else {
                                statusMessage = "الحافظة فارغة."
                            }
                        } label: {
                            Label("لصق", systemImage: "doc.on.clipboard")
                        }
                        Spacer()
                        Button(role: .destructive) {
                            sourceText = ""
                            arabicText = ""
                        } label: {
                            Label("مسح", systemImage: "trash")
                        }
                    }
                }

                Section {
                    Button {
                        Task { await translate() }
                    } label: {
                        if isWorking {
                            HStack {
                                ProgressView()
                                Text("جارٍ العمل…")
                            }
                        } else {
                            Label("ترجم إلى العربية", systemImage: "globe")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(isWorking || sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if !arabicText.isEmpty {
                    Section(header: Text("الترجمة العربية")) {
                        Text(arabicText)
                            .font(.body)
                            .textSelection(.enabled)
                        HStack {
                            Button {
                                UIPasteboard.general.string = arabicText
                                statusMessage = "نُسخت الترجمة."
                            } label: {
                                Label("نسخ", systemImage: "doc.on.doc")
                            }
                            Spacer()
                            ShareLink(item: arabicText) {
                                Label("مشاركة", systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }

                if let statusMessage {
                    Section {
                        Text(statusMessage)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("ترجمة اللعبة")
            .onChange(of: pickedItem) { _ in
                Task { await loadPickedImage() }
            }
            .onAppear {
                if selectedGameId == nil, let first = store.games.first {
                    selectedGameId = first.id
                    languageCode = first.sourceLanguageCode
                }
            }
        }
    }

    private func loadPickedImage() async {
        guard let pickedItem else { return }
        if let data = try? await pickedItem.loadTransferable(type: Data.self),
           let image = UIImage(data: data) {
            pickedImage = image
            statusMessage = "حُمّلت اللقطة. اضغط «اقرأ النص من اللقطة»."
        } else {
            statusMessage = "تعذّر تحميل الصورة المختارة."
        }
    }

    private func readScreenshot() async {
        guard let pickedImage else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let text = try await OCRService().recognizeText(
                in: pickedImage,
                language: SourceLanguage.byCode(languageCode)
            )
            sourceText = text
            statusMessage = "قُرئ النص من اللقطة. راجعه ثم اضغط «ترجم إلى العربية»."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func translate() async {
        isWorking = true
        defer { isWorking = false }
        do {
            let result = try await TranslationService().translate(
                text: sourceText,
                from: SourceLanguage.byCode(languageCode),
                glossary: store.glossary
            )
            arabicText = result
            store.addRecord(TranslationRecord(
                gameName: selectedGame?.name ?? "بدون لعبة",
                sourceLanguageCode: languageCode,
                sourceText: sourceText,
                arabicText: result
            ))
            statusMessage = "تمت الترجمة وحُفظت في السجل."
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}

// MARK: - المسرد

struct GlossaryView: View {
    @EnvironmentObject private var store: LauncherStore
    @State private var source = ""
    @State private var arabic = ""

    var body: some View {
        NavigationStack {
            List {
                Section(
                    header: Text("مصطلح جديد"),
                    footer: Text("تُستبدل هذه المصطلحات تلقائياً أثناء الترجمة، مثل أسماء الشخصيات والأسلحة والمهارات.")
                ) {
                    TextField("المصطلح الأصلي", text: $source)
                        .autocorrectionDisabled()
                    TextField("المقابل العربي الثابت", text: $arabic)
                    Button {
                        let term = GlossaryTerm(
                            source: source.trimmingCharacters(in: .whitespaces),
                            arabic: arabic.trimmingCharacters(in: .whitespaces)
                        )
                        store.addTerm(term)
                        source = ""
                        arabic = ""
                    } label: {
                        Label("أضف المصطلح", systemImage: "plus.circle.fill")
                    }
                    .disabled(
                        source.trimmingCharacters(in: .whitespaces).isEmpty
                            || arabic.trimmingCharacters(in: .whitespaces).isEmpty
                    )
                }

                Section(header: Text("مصطلحاتي")) {
                    if store.glossary.isEmpty {
                        Text("لا مصطلحات بعد.")
                            .foregroundColor(.secondary)
                    }
                    ForEach(store.glossary) { term in
                        HStack {
                            Text(term.source)
                            Spacer()
                            Image(systemName: "arrow.left")
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(term.arabic)
                                .fontWeight(.semibold)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.deleteTerm(term)
                            } label: {
                                Label("حذف", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("مسرد المصطلحات")
        }
    }
}

// MARK: - السجل

struct HistoryView: View {
    @EnvironmentObject private var store: LauncherStore
    @State private var confirmingClear = false

    var body: some View {
        NavigationStack {
            List {
                if store.history.isEmpty {
                    Text("لا ترجمات محفوظة بعد. ترجم أول نص من تبويب الترجمة.")
                        .foregroundColor(.secondary)
                }
                ForEach(store.history) { record in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(record.gameName)
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.accentColor)
                            Spacer()
                            Text(record.date, style: .date)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Text(record.sourceText)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(3)
                        Text(record.arabicText)
                            .font(.body)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.deleteRecord(record)
                        } label: {
                            Label("حذف", systemImage: "trash")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("سجل الترجمات")
            .toolbar {
                if !store.history.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button("مسح الكل", role: .destructive) {
                            confirmingClear = true
                        }
                    }
                }
            }
            .confirmationDialog("مسح سجل الترجمات؟", isPresented: $confirmingClear, titleVisibility: .visible) {
                Button("مسح الكل", role: .destructive) {
                    store.clearHistory()
                }
                Button("إلغاء", role: .cancel) {}
            }
        }
    }
}

// MARK: - حول IPA

struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("ما هذا التطبيق؟")) {
                    Text("لانشر رفيق لتعريب الألعاب على الآيفون: مكتبة ألعاب، قراءة نص لقطات الشاشة على الجهاز، ترجمة من أي لغة مدعومة إلى العربية، مسرد مصطلحات ثابت، وسجل ترجمات.")
                }
                Section(header: Text("حدود iOS الصادقة")) {
                    Text("لا يستطيع أي تطبيق على آيفون غير مكسور الحماية تعديل ملفات لعبة أخرى، أو تثبيت ملفات تعريب داخلها، أو الرسم فوقها أثناء اللعب كما تفعل لانشرات أندرويد. التوقيع بشهادة لا يغيّر هذه الحدود. لذلك يعمل هذا التطبيق بجانب اللعبة عبر لقطات الشاشة واللصق.")
                }
                Section(header: Text("الخصوصية")) {
                    Text("قراءة النص من اللقطة تتم على الجهاز. النص وحده يُرسل إلى خدمة الترجمة المجانية MyMemory لترجمته. لا تُرفع لقطاتك إلى أي خادم من هذا التطبيق، وبياناتك محفوظة على جهازك.")
                }
                Section(header: Text("التوقيع والتثبيت")) {
                    Text("يُبنى هذا التطبيق كملف IPA غير موقّع عبر GitHub Actions، ثم توقّعه بشهادتك أو بأدوات مثل ESign أو AltStore أو Sideloadly. بحساب Apple ID مجاني تنتهي الشهادة بعد 7 أيام وتحتاج إعادة توقيع بنفس الملف.")
                }
                Section(header: Text("الخطوات القادمة")) {
                    Text("نسخة قادمة يمكن أن تضيف امتداد مشاركة لترجمة اللقطة من داخل اللعبة، ونافذة صورة داخل صورة عائمة تعرض آخر ترجمة فوق اللعبة، ومفتاح ترجمة مدفوعاً لجودة أعلى وحدود أكبر.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("حول التطبيق")
        }
    }
}
