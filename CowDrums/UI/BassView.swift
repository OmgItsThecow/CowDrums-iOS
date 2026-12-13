import SwiftUI

struct BassView: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @State private var showPresetSheet = false
    @State private var pressedMidi: Int? = nil

    private struct WhiteKeyInfo: Identifiable {
        let midi: Int
        let label: String
        var id: Int { midi }
    }

    private struct BlackKeyInfo: Identifiable {
        let midi: Int
        let label: String
        let posUnits: CGFloat
        var id: Int { midi }
    }

    private let whiteKeys: [WhiteKeyInfo] = {
        let names = ["C", "D", "E", "F", "G", "A", "B"]
        let offsets = [0, 2, 4, 5, 7, 9, 11]
        var list: [WhiteKeyInfo] = []
        for oct in 1...3 {
            let base = (oct + 1) * 12
            for (i, off) in offsets.enumerated() {
                list.append(WhiteKeyInfo(midi: base + off, label: "\(names[i])\(oct)"))
            }
        }
        return list
    }()

    private let blackKeys: [BlackKeyInfo] = {
        let names = ["C#", "D#", "F#", "G#", "A#"]
        let offsets = [1, 3, 6, 8, 10]
        let posOffsets: [CGFloat] = [0.68, 1.68, 3.68, 4.68, 5.68]
        var list: [BlackKeyInfo] = []
        for oct in 1...3 {
            let base = (oct + 1) * 12
            let whiteStart = CGFloat((oct - 1) * 7)
            for i in 0..<offsets.count {
                list.append(BlackKeyInfo(midi: base + offsets[i], label: names[i], posUnits: whiteStart + posOffsets[i]))
            }
        }
        return list
    }()

    private var seqPlayingMidi: Int? {
        guard vm.isPlaying, vm.playbackStep >= 0 else { return nil }
        return vm.activePreset.patternFor(vm.selectedSlot).bassNotes[vm.playbackStep]
    }

    var body: some View {
        VStack(spacing: 8) {
            // Bass Preset Bar
            HStack {
                Button { vm.stepBassPreset(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(CowColors.textPrimary)
                        .frame(width: 36, height: 34)
                }
                Spacer()
                Button { showPresetSheet = true } label: {
                    Text("\(vm.bassPreset.gmProgram). \(vm.bassPreset.displayName)")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(CowColors.accentGreen)
                        .lineLimit(1)
                }
                Spacer()
                Button { vm.stepBassPreset(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(CowColors.textPrimary)
                        .frame(width: 36, height: 34)
                }
            }
            .padding(.horizontal, 6)
            .background(CowColors.surfacePanel)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(CowColors.borderSubtle, lineWidth: 1))
            .cornerRadius(6)

            // Tool strip + Bass Volume
            HStack(spacing: 10) {
                Button { vm.clearBassPattern() } label: {
                    Image(systemName: "trash")
                        .foregroundColor(CowColors.textSecondary)
                }
                Button { vm.toggleMetronome() } label: {
                    Image(systemName: "metronome")
                        .foregroundColor(vm.metronomeEnabled ? CowColors.accentGreen : CowColors.textSecondary)
                }
                Button { vm.toggleLiveRecord() } label: {
                    Circle()
                        .fill(vm.liveRecordEnabled ? CowColors.accentRed : CowColors.textMuted)
                        .frame(width: 12, height: 12)
                }
                Divider().frame(height: 20).overlay(CowColors.borderSubtle)
                Image(systemName: "speaker.wave.2")
                    .font(.caption)
                    .foregroundColor(CowColors.textSecondary)
                Slider(
                    value: Binding(
                        get: { Double(vm.bassVolume) },
                        set: { vm.setBassVolume(Float($0)) }
                    ),
                    in: 0...1.25
                )
                .tint(CowColors.accentGreen)
                Text("\(Int((vm.bassVolume * 100).rounded()))%")
                    .font(.caption.monospacedDigit())
                    .foregroundColor(CowColors.textSecondary)
                    .frame(width: 38, alignment: .trailing)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(CowColors.surfacePanel)
            .cornerRadius(6)

            // Expressive 3-octave scrollable piano keyboard (hold-to-sustain + vertical touch velocity)
            GeometryReader { geo in
                let whiteW = max(44, geo.size.width / 8.0)
                let blackW = whiteW * 0.64
                let totalW = whiteW * CGFloat(whiteKeys.count)
                let keyH = min(max(geo.size.height, 180), 260)

                ScrollView(.horizontal, showsIndicators: true) {
                    ZStack(alignment: .topLeading) {
                        HStack(spacing: 0) {
                            ForEach(whiteKeys) { key in
                                ExpressiveBassKey(
                                    midi: key.midi,
                                    label: key.label,
                                    isBlack: false,
                                    isLit: pressedMidi == key.midi || seqPlayingMidi == key.midi,
                                    width: whiteW,
                                    height: keyH,
                                    onPress: { vel in
                                        pressedMidi = key.midi
                                        vm.triggerBassNote(key.midi, velocity: vel)
                                    },
                                    onRelease: {
                                        if pressedMidi == key.midi { pressedMidi = nil }
                                        vm.releaseBassNote(key.midi)
                                    }
                                )
                            }
                        }

                        ForEach(blackKeys) { key in
                            ExpressiveBassKey(
                                midi: key.midi,
                                label: key.label,
                                isBlack: true,
                                isLit: pressedMidi == key.midi || seqPlayingMidi == key.midi,
                                width: blackW,
                                height: keyH * 0.58,
                                onPress: { vel in
                                    pressedMidi = key.midi
                                    vm.triggerBassNote(key.midi, velocity: vel)
                                },
                                onRelease: {
                                    if pressedMidi == key.midi { pressedMidi = nil }
                                    vm.releaseBassNote(key.midi)
                                }
                            )
                            .offset(x: key.posUnits * whiteW)
                        }
                    }
                    .frame(width: totalW, height: keyH)
                }
            }
            .frame(maxHeight: 260)

            Text("Hold keys to sustain · Tap lower on keys for stronger attack · Syncs with beat accents")
                .font(.system(size: 11))
                .foregroundColor(CowColors.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            Spacer()
        }
        .padding(8)
        .sheet(isPresented: $showPresetSheet) {
            NavigationStack {
                List {
                    ForEach(BassPreset.allCases) { bp in
                        Button {
                            vm.selectBassPreset(bp)
                            showPresetSheet = false
                        } label: {
                            HStack {
                                Text("\(bp.gmProgram). \(bp.displayName)")
                                    .foregroundColor(bp == vm.bassPreset ? CowColors.accentGreen : CowColors.textPrimary)
                                    .fontWeight(bp == vm.bassPreset ? .bold : .regular)
                                Spacer()
                                if bp == vm.bassPreset {
                                    Image(systemName: "checkmark").foregroundColor(CowColors.accentGreen)
                                }
                            }
                        }
                        .listRowBackground(CowColors.surfaceCard)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(CowColors.bgDark)
                .navigationTitle("Bass Presets")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
    }
}

private struct ExpressiveBassKey: View {
    let midi: Int
    let label: String
    let isBlack: Bool
    let isLit: Bool
    let width: CGFloat
    let height: CGFloat
    let onPress: (Float) -> Void
    let onRelease: () -> Void

    @State private var isDown = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 5)
                .fill(
                    isLit
                        ? CowColors.accentGreen
                        : (isBlack ? Color(hex: 0x1A1E24) : Color(hex: 0xECEFF1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(Color.black.opacity(0.65), lineWidth: 1)
                )
            Text(label)
                .font(.system(size: isBlack ? 10 : 12, weight: label.hasPrefix("C") ? .bold : .medium))
                .foregroundColor(
                    isLit ? CowColors.onAccent : (isBlack ? .white : (label.hasPrefix("C") ? CowColors.accentGreenDim : CowColors.bgDark))
                )
                .padding(.bottom, isBlack ? 8 : 10)
        }
        .frame(width: width - (isBlack ? 0 : 2), height: height)
        .padding(.horizontal, isBlack ? 0 : 1)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isDown {
                        isDown = true
                        let yFrac = Float(min(max(value.location.y / max(height, 1), 0), 1))
                        let vel: Float = 0.65 + 0.35 * yFrac
                        onPress(vel)
                    }
                }
                .onEnded { _ in
                    isDown = false
                    onRelease()
                }
        )
    }
}
