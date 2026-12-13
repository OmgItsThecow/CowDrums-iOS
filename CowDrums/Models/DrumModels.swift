import Foundation

enum DrumInstrument: String, CaseIterable, Codable, Identifiable, Hashable {
    case KICK
    case SNARE
    case RIM
    case CLAP
    case CHH
    case OHH
    case LOW_TOM
    case MID_TOM
    case HIGH_TOM
    case CRASH
    case RIDE
    case PERC

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .KICK: return "KCK"
        case .SNARE: return "SNR"
        case .RIM: return "RIM"
        case .CLAP: return "CLP"
        case .CHH: return "CHH"
        case .OHH: return "OHH"
        case .LOW_TOM: return "LTOM"
        case .MID_TOM: return "MTOM"
        case .HIGH_TOM: return "HTOM"
        case .CRASH: return "CRSH"
        case .RIDE: return "RIDE"
        case .PERC: return "PERC"
        }
    }

    var displayName: String {
        switch self {
        case .KICK: return "Kick"
        case .SNARE: return "Snare"
        case .RIM: return "Rimshot"
        case .CLAP: return "Clap"
        case .CHH: return "Closed HH"
        case .OHH: return "Open HH"
        case .LOW_TOM: return "Low Tom"
        case .MID_TOM: return "Mid Tom"
        case .HIGH_TOM: return "High Tom"
        case .CRASH: return "Crash"
        case .RIDE: return "Ride"
        case .PERC: return "Cowbell/Perc"
        }
    }

    var gmNote: Int {
        switch self {
        case .KICK: return 36
        case .SNARE: return 38
        case .RIM: return 37
        case .CLAP: return 39
        case .CHH: return 42
        case .OHH: return 46
        case .LOW_TOM: return 45
        case .MID_TOM: return 47
        case .HIGH_TOM: return 50
        case .CRASH: return 49
        case .RIDE: return 51
        case .PERC: return 56
        }
    }

    var fallbackGmNotes: [Int] {
        switch self {
        case .KICK: return [35]
        case .SNARE: return [40]
        case .RIM: return [38]
        case .CLAP: return [38]
        case .CHH: return [44]
        case .OHH: return [42]
        case .LOW_TOM: return [41, 43]
        case .MID_TOM: return [48]
        case .HIGH_TOM: return [48, 47]
        case .CRASH: return [57, 55]
        case .RIDE: return [59, 53]
        case .PERC: return [54, 75, 60, 62]
        }
    }

    var chokeGroup: Int {
        switch self {
        case .CHH, .OHH: return 1
        default: return 0
        }
    }

    var categoryGmNotes: [Int] {
        switch self {
        case .KICK: return [36, 35]
        case .SNARE: return [38, 40, 37]
        case .RIM: return [37, 38, 40]
        case .CLAP: return [39, 38, 40]
        case .CHH: return [42, 44]
        case .OHH: return [46, 42, 44]
        case .LOW_TOM: return [45, 41, 43]
        case .MID_TOM: return [47, 48, 45]
        case .HIGH_TOM: return [50, 48, 47]
        case .CRASH: return [49, 57, 55, 52]
        case .RIDE: return [51, 59, 53]
        case .PERC: return [56, 54, 75, 60, 61, 62, 63, 64, 65, 66, 69, 70, 81]
        }
    }

    var sfSymbol: String {
        switch self {
        case .KICK: return "circle.circle"
        case .SNARE: return "cylinder.split.1x2"
        case .RIM: return "circle.dashed"
        case .CLAP: return "hands.clap"
        case .CHH: return "minus.circle"
        case .OHH: return "equal.circle"
        case .LOW_TOM: return "cylinder"
        case .MID_TOM: return "cylinder"
        case .HIGH_TOM: return "cylinder"
        case .CRASH: return "sun.max"
        case .RIDE: return "record.circle"
        case .PERC: return "bell"
        }
    }
}

enum TimeSignature: String, CaseIterable, Codable, Identifiable {
    case FOUR_FOUR
    case THREE_FOUR
    case SIX_EIGHT
    case FIVE_FOUR
    case SEVEN_EIGHT

    var id: String { rawValue }

    var label: String {
        switch self {
        case .FOUR_FOUR: return "4/4"
        case .THREE_FOUR: return "3/4"
        case .SIX_EIGHT: return "6/8"
        case .FIVE_FOUR: return "5/4"
        case .SEVEN_EIGHT: return "7/8"
        }
    }

    var stepsPerBar: Int {
        switch self {
        case .FOUR_FOUR: return 16
        case .THREE_FOUR: return 12
        case .SIX_EIGHT: return 12
        case .FIVE_FOUR: return 20
        case .SEVEN_EIGHT: return 14
        }
    }

    var stepsPerBeat: Int {
        switch self {
        case .SIX_EIGHT, .SEVEN_EIGHT: return 2
        default: return 4
        }
    }
}

enum PatternSlot: String, CaseIterable, Codable, Identifiable {
    case MAIN_A
    case VAR_B
    case FILL

    var id: String { rawValue }

    var label: String {
        switch self {
        case .MAIN_A: return "MAIN A"
        case .VAR_B: return "VAR B"
        case .FILL: return "FILL"
        }
    }

    var chipLabel: String {
        switch self {
        case .MAIN_A: return "A"
        case .VAR_B: return "B"
        case .FILL: return "FILL"
        }
    }
}

enum StepVelocity {
    static let off = 0
    static let soft = 1
    static let medium = 2
    static let accent = 3

    static func toGain(_ level: Int) -> Float {
        switch level {
        case soft: return 0.36
        case medium: return 0.72
        case accent: return 1.0
        default: return 0.0
        }
    }

    static func cycle(_ current: Int) -> Int {
        switch current {
        case off: return medium
        case medium: return accent
        case accent: return soft
        default: return off
        }
    }
}

enum DrumGenre: String, CaseIterable, Codable, Identifiable {
    case ROCK
    case POP
    case EDM
    case HIP_HOP
    case REGGAE_SKA
    case FUNK
    case JAZZ
    case LATIN
    case ODD_TIME
    case POST_PUNK
    case METAL
    case AFRO_RNB
    case CUSTOM

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ROCK: return "Rock"
        case .POP: return "Indie & Pop"
        case .EDM: return "Electronic"
        case .HIP_HOP: return "Rap & Hip-Hop"
        case .REGGAE_SKA: return "Reggae & Ska"
        case .FUNK: return "Funk & R&B"
        case .JAZZ: return "Jazz & Blues"
        case .LATIN: return "Latin"
        case .ODD_TIME: return "Odd Time"
        case .POST_PUNK: return "Post-Punk"
        case .METAL: return "Metal"
        case .AFRO_RNB: return "Afro & R&B"
        case .CUSTOM: return "My Presets"
        }
    }
}

enum BuiltInKit: String, CaseIterable, Codable, Identifiable {
    case ACOUSTIC
    case ROOM
    case ROCK_METAL
    case JAZZ_BRUSH
    case BRUSH
    case TR_808
    case TR_909
    case ELECTRONIC
    case LATIN
    case ORCHESTRAL
    case LOFI
    case INDIE_GARAGE
    case SYNTHWAVE_80S
    case REGGAE_DUB
    case TECHNO_PSY
    case BOOM_BAP
    case TRAP_808
    case VINTAGE_FUNK
    case AFRO_LATIN
    case MODERN_METAL
    case LINN_SYNTHWAVE

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ACOUSTIC: return "Standard Studio"
        case .ROOM: return "Live Room Rock"
        case .ROCK_METAL: return "Power Rock & Metal"
        case .JAZZ_BRUSH: return "Jazz Acoustic"
        case .BRUSH: return "Jazz Brush"
        case .TR_808: return "TR-808 / 909"
        case .TR_909: return "Club Dance"
        case .ELECTRONIC: return "Electronic"
        case .LATIN: return "Standard 2 / Latin"
        case .ORCHESTRAL: return "Orchestral"
        case .LOFI: return "Lo-Fi Warm"
        case .INDIE_GARAGE: return "Indie & Post-Punk"
        case .SYNTHWAVE_80S: return "80s Synthwave"
        case .REGGAE_DUB: return "Reggae / Dub"
        case .TECHNO_PSY: return "Techno / Psy 909"
        case .BOOM_BAP: return "Boom-Bap MPC"
        case .TRAP_808: return "Modern Trap / 808"
        case .VINTAGE_FUNK: return "Vintage 70s Funk"
        case .AFRO_LATIN: return "Afro-Cuban / Latin"
        case .MODERN_METAL: return "Modern Metal / Djent"
        case .LINN_SYNTHWAVE: return "LinnDrum Synthwave"
        }
    }

    var subtitle: String {
        switch self {
        case .ACOUSTIC: return "Real acoustic studio drum kit (SF2)"
        case .ROOM: return "Natural resonant room acoustic kit (SF2)"
        case .ROCK_METAL: return "Heavy punchy acoustic rock/metal kit (SF2)"
        case .JAZZ_BRUSH: return "Warm bebop & fusion acoustic kit (SF2)"
        case .BRUSH: return "Real brushed snare & mellow jazz kit (SF2)"
        case .TR_808: return "Classic analog drum machine samples (SF2)"
        case .TR_909: return "Punchy house & club drum samples (SF2)"
        case .ELECTRONIC: return "Crisp modern electronic kit (SF2)"
        case .LATIN: return "Bright acoustic kit with rim & perc (SF2)"
        case .ORCHESTRAL: return "Concert bass drum, snare & cymbals (SF2)"
        case .LOFI: return "Vintage tape-filtered acoustic kit (SF2)"
        case .INDIE_GARAGE: return "Dry dampened tape-warm garage & post-punk kit (SF2)"
        case .SYNTHWAVE_80S: return "Linn/DMX punch with gated-reverb snare & toms (SF2)"
        case .REGGAE_DUB: return "Deep kick, high-tuned snare & dub spring rimshot (SF2)"
        case .TECHNO_PSY: return "Laser-tight psytrance/techno kick & bright 909 hats (SF2)"
        case .BOOM_BAP: return "Dusty 12-bit MPC60/SP-1200 hip-hop breakbeat kit (SF2)"
        case .TRAP_808: return "Saturated 808 sub-kick, crisp trap hats & sharp clap (SF2)"
        case .VINTAGE_FUNK: return "Dry dead-muted Motown & soul breakbeat kit (SF2)"
        case .AFRO_LATIN: return "Congas, bongos, clave, shaker & tight Latin kit (SF2)"
        case .MODERN_METAL: return "Clicky compressed metal kick & cracky piccolo snare (SF2)"
        case .LINN_SYNTHWAVE: return "Authentic LinnDrum kick, huge gated snare & Simmons toms (SF2)"
        }
    }

    var sf2Preset: Int {
        switch self {
        case .ACOUSTIC: return 0
        case .ROOM: return 8
        case .ROCK_METAL: return 16
        case .JAZZ_BRUSH: return 32
        case .BRUSH: return 40
        case .TR_808: return 25
        case .TR_909: return 26
        case .ELECTRONIC: return 24
        case .LATIN: return 1
        case .ORCHESTRAL: return 48
        case .LOFI: return 0
        case .INDIE_GARAGE: return 56
        case .SYNTHWAVE_80S: return 57
        case .REGGAE_DUB: return 58
        case .TECHNO_PSY: return 59
        case .BOOM_BAP: return 60
        case .TRAP_808: return 61
        case .VINTAGE_FUNK: return 62
        case .AFRO_LATIN: return 63
        case .MODERN_METAL: return 64
        case .LINN_SYNTHWAVE: return 65
        }
    }

    var applyLoFiFilter: Bool {
        self == .LOFI
    }
}

enum PadGridLayout: String, CaseIterable, Codable, Identifiable {
    case GRID_4X3, GRID_3X4, GRID_6X2, GRID_2X6, GRID_3X3
    case GRID_4X2, GRID_2X4, GRID_3X2, GRID_2X3, GRID_2X2
    case GRID_4X1, GRID_1X4, GRID_2X1, GRID_1X2, GRID_1X1

    var id: String { rawValue }

    var cols: Int {
        switch self {
        case .GRID_4X3, .GRID_4X2, .GRID_4X1: return 4
        case .GRID_3X4, .GRID_3X3, .GRID_3X2: return 3
        case .GRID_6X2: return 6
        case .GRID_2X6, .GRID_2X4, .GRID_2X3, .GRID_2X2, .GRID_2X1: return 2
        case .GRID_1X4, .GRID_1X2, .GRID_1X1: return 1
        }
    }

    var rows: Int {
        switch self {
        case .GRID_2X6: return 6
        case .GRID_3X4, .GRID_2X4, .GRID_1X4: return 4
        case .GRID_4X3, .GRID_3X3, .GRID_2X3: return 3
        case .GRID_6X2, .GRID_4X2, .GRID_3X2, .GRID_2X2, .GRID_1X2: return 2
        case .GRID_4X1, .GRID_2X1, .GRID_1X1: return 1
        }
    }

    var perPage: Int { cols * rows }
    var label: String { "\(cols)×\(rows)" }
}

enum BassPreset: String, CaseIterable, Codable, Identifiable {
    case FINGERED_BASS
    case PICKED_BASS
    case FRETLESS_BASS
    case SLAP_BASS_1
    case SLAP_BASS_2
    case SYNTH_BASS_1
    case SYNTH_BASS_2
    case SUB_808
    case ACID_303
    case REESE_BASS

    var id: String { rawValue }

    var gmProgram: Int {
        switch self {
        case .FINGERED_BASS: return 33
        case .PICKED_BASS: return 34
        case .FRETLESS_BASS: return 35
        case .SLAP_BASS_1: return 36
        case .SLAP_BASS_2: return 37
        case .SYNTH_BASS_1: return 38
        case .SYNTH_BASS_2: return 39
        case .SUB_808: return 40
        case .ACID_303: return 41
        case .REESE_BASS: return 42
        }
    }

    var displayName: String {
        switch self {
        case .FINGERED_BASS: return "FINGERED BASS"
        case .PICKED_BASS: return "PICKED BASS"
        case .FRETLESS_BASS: return "FRETLESS BASS"
        case .SLAP_BASS_1: return "SLAP BASS 1"
        case .SLAP_BASS_2: return "SLAP BASS 2"
        case .SYNTH_BASS_1: return "SYNTH BASS 1"
        case .SYNTH_BASS_2: return "SYNTH BASS 2"
        case .SUB_808: return "SUB 808 BASS"
        case .ACID_303: return "ACID 303 BASS"
        case .REESE_BASS: return "REESE / NEURO BASS"
        }
    }

    var bank: Int { 0 }
}

struct StepPattern: Codable, Equatable {
    var stepCount: Int = 16
    var rows: [String: [Int]] = [:]
    var bassNotes: [Int: Int] = [:]

    enum CodingKeys: String, CodingKey {
        case stepCount, rows, bassNotes
    }

    init(stepCount: Int = 16, rows: [String: [Int]] = [:], bassNotes: [Int: Int] = [:]) {
        self.stepCount = stepCount
        self.rows = rows
        self.bassNotes = bassNotes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.stepCount = try c.decodeIfPresent(Int.self, forKey: .stepCount) ?? 16
        self.rows = try c.decodeIfPresent([String: [Int]].self, forKey: .rows) ?? [:]
        if let stringMap = try c.decodeIfPresent([String: Int].self, forKey: .bassNotes) {
            var map: [Int: Int] = [:]
            for (k, v) in stringMap {
                if let step = Int(k) { map[step] = v }
            }
            self.bassNotes = map
        } else {
            self.bassNotes = [:]
        }
    }

    func velocityAt(_ instrument: DrumInstrument, step: Int) -> Int {
        guard let row = rows[instrument.rawValue], step >= 0, step < row.count else { return 0 }
        return row[step]
    }

    func withVelocity(_ instrument: DrumInstrument, step: Int, velocity: Int) -> StepPattern {
        guard step >= 0, step < stepCount else { return self }
        var nextRows = rows
        var row = nextRows[instrument.rawValue] ?? Array(repeating: 0, count: stepCount)
        if row.count < stepCount {
            row.append(contentsOf: Array(repeating: 0, count: stepCount - row.count))
        }
        row[step] = min(max(velocity, 0), 3)
        nextRows[instrument.rawValue] = row
        return StepPattern(stepCount: stepCount, rows: nextRows, bassNotes: bassNotes)
    }

    func withBassNote(step: Int, midiNote: Int?) -> StepPattern {
        var next = bassNotes
        if let midiNote { next[step] = midiNote } else { next.removeValue(forKey: step) }
        return StepPattern(stepCount: stepCount, rows: rows, bassNotes: next)
    }

    func clearBass() -> StepPattern {
        StepPattern(stepCount: stepCount, rows: rows, bassNotes: [:])
    }

    func cleared() -> StepPattern {
        StepPattern(stepCount: stepCount, rows: [:], bassNotes: [:])
    }

    func resized(to newStepCount: Int) -> StepPattern {
        guard newStepCount > 0, newStepCount != stepCount else { return self }
        var nextRows: [String: [Int]] = [:]
        for (k, v) in rows {
            var newRow = Array(repeating: 0, count: newStepCount)
            for i in 0..<newStepCount {
                if !v.isEmpty { newRow[i] = v[i % v.count] }
            }
            nextRows[k] = newRow
        }
        var nextBass: [Int: Int] = [:]
        for i in 0..<newStepCount {
            if let src = bassNotes[i % max(stepCount, 1)] {
                nextBass[i] = src
            }
        }
        return StepPattern(stepCount: newStepCount, rows: nextRows, bassNotes: nextBass)
    }
}

struct DrumPreset: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var genre: DrumGenre
    var subcategory: String = ""
    var description: String = ""
    var bpm: Int = 120
    var swing: Float = 0.0
    var timeSignature: TimeSignature = .FOUR_FOUR
    var recommendedKit: BuiltInKit = .ROOM
    var mainA: StepPattern
    var varB: StepPattern
    var fill: StepPattern
    var isCustom: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, name, genre, subcategory, description, bpm, swing
        case timeSignature, recommendedKit, mainA, varB, fill, isCustom
    }

    init(
        id: String,
        name: String,
        genre: DrumGenre,
        subcategory: String = "",
        description: String = "",
        bpm: Int = 120,
        swing: Float = 0.0,
        timeSignature: TimeSignature = .FOUR_FOUR,
        recommendedKit: BuiltInKit = .ROOM,
        mainA: StepPattern,
        varB: StepPattern,
        fill: StepPattern,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.genre = genre
        self.subcategory = subcategory
        self.description = description
        self.bpm = bpm
        self.swing = swing
        self.timeSignature = timeSignature
        self.recommendedKit = recommendedKit
        self.mainA = mainA
        self.varB = varB
        self.fill = fill
        self.isCustom = isCustom
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.name = try c.decode(String.self, forKey: .name)
        self.genre = try c.decodeIfPresent(DrumGenre.self, forKey: .genre) ?? .ROCK
        self.subcategory = try c.decodeIfPresent(String.self, forKey: .subcategory) ?? ""
        self.description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        self.bpm = try c.decodeIfPresent(Int.self, forKey: .bpm) ?? 120
        self.swing = try c.decodeIfPresent(Float.self, forKey: .swing) ?? 0.0
        self.timeSignature = try c.decodeIfPresent(TimeSignature.self, forKey: .timeSignature) ?? .FOUR_FOUR
        self.recommendedKit = try c.decodeIfPresent(BuiltInKit.self, forKey: .recommendedKit) ?? .ROOM
        self.mainA = try c.decodeIfPresent(StepPattern.self, forKey: .mainA) ?? StepPattern()
        self.varB = try c.decodeIfPresent(StepPattern.self, forKey: .varB) ?? StepPattern()
        self.fill = try c.decodeIfPresent(StepPattern.self, forKey: .fill) ?? StepPattern()
        self.isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
    }

    func patternFor(_ slot: PatternSlot) -> StepPattern {
        switch slot {
        case .MAIN_A: return mainA
        case .VAR_B: return varB
        case .FILL: return fill
        }
    }

    func withPattern(_ slot: PatternSlot, _ pattern: StepPattern) -> DrumPreset {
        var copy = self
        switch slot {
        case .MAIN_A: copy.mainA = pattern
        case .VAR_B: copy.varB = pattern
        case .FILL: copy.fill = pattern
        }
        return copy
    }
}

struct ChannelMix: Codable, Equatable {
    var volume: Float = 0.85
    var pan: Float = 0.0
    var pitchSemitones: Float = 0.0
    var muted: Bool = false
    var solo: Bool = false
}

struct MixerEffects: Codable, Equatable {
    var filterCutoff: Float = 1.0
    var filterResonance: Float = 0.0
    var reverbMix: Float = 0.0
    var delayMix: Float = 0.0
    var delayFeedback: Float = 0.38
    var drive: Float = 0.0
    var masterVolume: Float = 0.85
    var bypass: Bool = false
}

struct PadConfig: Codable, Equatable {
    var soundGmNote: Int? = nil
    var kitOverride: BuiltInKit? = nil
    var chokeGroup: Int = 0
    var midiInputNote: Int = 36
}

struct SongSection: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var presetId: String
    var presetName: String
    var slot: PatternSlot = .MAIN_A
    var bars: Int = 4
    var playFillOnLastBar: Bool = true
}

struct GmDrumSound: Identifiable, Hashable {
    let note: Int
    let name: String
    var id: Int { note }
}

enum GmDrumCatalog {
    static let all: [GmDrumSound] = [
        GmDrumSound(note: 35, name: "Acoustic Bass Drum"),
        GmDrumSound(note: 36, name: "Bass Drum 1"),
        GmDrumSound(note: 37, name: "Side Stick / Rimshot"),
        GmDrumSound(note: 38, name: "Acoustic Snare"),
        GmDrumSound(note: 39, name: "Hand Clap"),
        GmDrumSound(note: 40, name: "Electric Snare"),
        GmDrumSound(note: 41, name: "Low Floor Tom"),
        GmDrumSound(note: 42, name: "Closed Hi-Hat"),
        GmDrumSound(note: 43, name: "High Floor Tom"),
        GmDrumSound(note: 44, name: "Pedal Hi-Hat"),
        GmDrumSound(note: 45, name: "Low Tom"),
        GmDrumSound(note: 46, name: "Open Hi-Hat"),
        GmDrumSound(note: 47, name: "Low-Mid Tom"),
        GmDrumSound(note: 48, name: "Hi-Mid Tom"),
        GmDrumSound(note: 49, name: "Crash Cymbal 1"),
        GmDrumSound(note: 50, name: "High Tom"),
        GmDrumSound(note: 51, name: "Ride Cymbal 1"),
        GmDrumSound(note: 52, name: "Chinese Cymbal"),
        GmDrumSound(note: 53, name: "Ride Bell"),
        GmDrumSound(note: 54, name: "Tambourine"),
        GmDrumSound(note: 55, name: "Splash Cymbal"),
        GmDrumSound(note: 56, name: "Cowbell"),
        GmDrumSound(note: 57, name: "Crash Cymbal 2"),
        GmDrumSound(note: 59, name: "Ride Cymbal 2"),
        GmDrumSound(note: 60, name: "Hi Bongo"),
        GmDrumSound(note: 61, name: "Low Bongo"),
        GmDrumSound(note: 62, name: "Mute Hi Conga"),
        GmDrumSound(note: 63, name: "Open Hi Conga"),
        GmDrumSound(note: 64, name: "Low Conga"),
        GmDrumSound(note: 65, name: "High Timbale"),
        GmDrumSound(note: 66, name: "Low Timbale"),
        GmDrumSound(note: 69, name: "Cabasa"),
        GmDrumSound(note: 70, name: "Maracas"),
        GmDrumSound(note: 75, name: "Claves"),
        GmDrumSound(note: 81, name: "Open Triangle")
    ]

    static func nameFor(_ note: Int) -> String {
        all.first(where: { $0.note == note })?.name ?? "GM Note \(note)"
    }
}
