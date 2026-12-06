import AVFoundation
import Observation

/// Bir sayfanın sesli okunacak metni: sırayla okunan parçalar ve içeriğin dili.
struct NarrationScript: Equatable {
    let segments: [String]
    /// İçerik dili ("tr", "pt"); ses bu dile göre seçilir.
    let language: String

    init(page: IssuePage, fallbackLanguage: String) {
        switch page {
        case .story(let story):
            language = story.language ?? fallbackLanguage
            segments = Self.clean([story.kindLabel, story.title, story.whatHappened, story.context, story.whyItMatters, story.keyIdea])
        case .todayILearned(let til):
            language = til.language ?? fallbackLanguage
            segments = Self.clean([page.kicker, til.title, til.text])
        case .question(let question):
            language = question.language ?? fallbackLanguage
            segments = Self.clean([page.kicker, question.prompt, question.detail ?? ""] + question.options)
        }
    }

    private static func clean(_ parts: [String]) -> [String] {
        parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// İçerik dilinin seslendirme dili (BCP 47). Portekizce içerik Brezilya Portekizcesidir.
    static func voiceLanguage(for contentLanguage: String) -> String {
        switch contentLanguage {
        case "tr": "tr-TR"
        case "en": "en-US"
        case "de": "de-DE"
        case "fr": "fr-FR"
        case "es": "es-ES"
        case "it": "it-IT"
        case "pt": "pt-BR"
        case "nl": "nl-NL"
        case "ar": "ar-001"
        case "ja": "ja-JP"
        default: contentLanguage
        }
    }
}

/// Sayıyı iOS'un yerleşik sesiyle okur. Sunucu ya da hesap gerektirmez; ses cihazda üretilir.
/// Bir sayfa bitince `onPageFinished` çağrılır, okuma ekranı sıradaki sayfaya geçer.
@Observable
final class IssueNarrator: NSObject {
    enum State: Equatable {
        case idle
        case speaking
        case paused
    }

    private(set) var state: State = .idle
    /// Sayfanın son parçası da okundu. Elle durdurulunca çağrılmaz.
    @ObservationIgnored var onPageFinished: (() -> Void)?

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    /// Sayfanın son parçası; bitince sayfa tamamlanmış sayılır.
    @ObservationIgnored private var lastUtterance: AVSpeechUtterance?

    var isActive: Bool { state != .idle }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Verilen sayfayı baştan okur; okunan başka bir sayfa varsa keser.
    func speak(_ script: NarrationScript) {
        cancelCurrent()
        guard !script.segments.isEmpty else { return }
        activateAudioSession()
        let voice = AVSpeechSynthesisVoice(language: NarrationScript.voiceLanguage(for: script.language))
        for (index, segment) in script.segments.enumerated() {
            let utterance = AVSpeechUtterance(string: segment)
            utterance.voice = voice
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.96
            // Başlık ve bölümler arasında kısa bir nefes.
            utterance.postUtteranceDelay = index < 2 ? 0.45 : 0.3
            if index == script.segments.count - 1 { lastUtterance = utterance }
            synthesizer.speak(utterance)
        }
        state = .speaking
    }

    func pause() {
        guard state == .speaking else { return }
        synthesizer.pauseSpeaking(at: .word)
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        synthesizer.continueSpeaking()
        state = .speaking
    }

    func stop() {
        cancelCurrent()
        state = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func cancelCurrent() {
        lastUtterance = nil
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    /// Sessiz moddayken ve ekran kilitliyken de duyulsun diye konuşma oturumu açılır.
    private func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
    }

    private func finished(_ utteranceID: ObjectIdentifier) {
        guard let lastUtterance, ObjectIdentifier(lastUtterance) == utteranceID else { return }
        self.lastUtterance = nil
        state = .idle
        onPageFinished?()
    }
}

extension IssueNarrator: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in self.finished(id) }
    }
}
