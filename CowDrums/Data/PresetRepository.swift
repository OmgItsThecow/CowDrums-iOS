import Foundation

final class PresetRepository {
    private var bundledSf2Cache: Data?
    private let lock = NSLock()

    private var documentsDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }

    private var customPresetsURL: URL {
        documentsDir.appendingPathComponent("custom_presets.json")
    }

    private var songSectionsURL: URL {
        documentsDir.appendingPathComponent("song_sections.json")
    }

    func loadBundledPresets() -> [DrumPreset] {
        guard let url = Bundle.main.url(forResource: "presets", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([DrumPreset].self, from: data),
              !decoded.isEmpty else {
            return [fallbackPreset()]
        }
        return decoded
    }

    func loadBundledSf2Data() -> Data? {
        lock.lock()
        if let cached = bundledSf2Cache {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard let url = Bundle.main.url(forResource: "GeneralUser_GS_Drums", withExtension: "sf2"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        lock.lock()
        bundledSf2Cache = data
        lock.unlock()
        return data
    }

    func clearMemoryCaches() {
        lock.lock()
        bundledSf2Cache = nil
        lock.unlock()
    }

    func loadCustomPresets() -> [DrumPreset] {
        guard let data = try? Data(contentsOf: customPresetsURL),
              let decoded = try? JSONDecoder().decode([DrumPreset].self, from: data) else {
            return []
        }
        return decoded
    }

    func saveCustomPresets(_ presets: [DrumPreset]) {
        if let data = try? JSONEncoder().encode(presets) {
            try? data.write(to: customPresetsURL, options: .atomic)
        }
    }

    func loadSongSections() -> [SongSection] {
        guard let data = try? Data(contentsOf: songSectionsURL),
              let decoded = try? JSONDecoder().decode([SongSection].self, from: data) else {
            return []
        }
        return decoded
    }

    func saveSongSections(_ sections: [SongSection]) {
        if let data = try? JSONEncoder().encode(sections) {
            try? data.write(to: songSectionsURL, options: .atomic)
        }
    }

    private func fallbackPreset() -> DrumPreset {
        let main = StepPattern(
            stepCount: 16,
            rows: [
                DrumInstrument.KICK.rawValue: [3,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0],
                DrumInstrument.SNARE.rawValue: [0,0,0,0,3,0,0,0,0,0,0,0,3,0,0,0],
                DrumInstrument.CHH.rawValue: [3,0,2,0,3,0,2,0,3,0,2,0,3,0,2,0]
            ]
        )
        return DrumPreset(
            id: "fallback_rock",
            name: "Classic 8th Rock",
            genre: .ROCK,
            subcategory: "Classic & Hard",
            description: "Driving 8th-note rock groove",
            bpm: 120,
            recommendedKit: .ROOM,
            mainA: main,
            varB: main,
            fill: main
        )
    }
}
