import SwiftUI

struct PerformView: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    let onOpenKitPicker: () -> Void

    @State private var editMode = false
    @State private var editingPad: DrumInstrument? = nil

    private var totalPages: Int {
        max(1, (DrumInstrument.allCases.count + vm.padGridLayout.perPage - 1) / vm.padGridLayout.perPage)
    }

    private var visibleInstruments: [DrumInstrument] {
        let all = DrumInstrument.allCases
        let perPage = vm.padGridLayout.perPage
        let safePage = min(max(vm.padGridPage, 0), totalPages - 1)
        let start = safePage * perPage
        let end = min(start + perPage, all.count)
        return Array(all[start..<end])
    }

    var body: some View {
        VStack(spacing: 4) {
            // Kit switcher bar: < 8. LIVE ROOM ROCK >
            HStack {
                Button { vm.stepBuiltInKit(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(CowColors.textPrimary)
                        .frame(width: 36, height: 34)
                }
                Spacer()
                Button(action: onOpenKitPicker) {
                    Text("\(vm.activeKit.sf2Preset). \(vm.activeKit.displayName.uppercased())")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(CowColors.accentGreen)
                        .lineLimit(1)
                }
                Spacer()
                Button { vm.stepBuiltInKit(1) } label: {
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

            // Compact tool strip: Clear, A/B/FILL, Metro, Rec, Grid Layout, Edit Pads
            HStack(spacing: 4) {
                Button { vm.clearActiveSlot() } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(CowColors.textSecondary)
                        .frame(width: 30, height: 30)
                }

                ForEach(PatternSlot.allCases) { slot in
                    let active = (slot == .FILL && vm.fillActive) || (vm.selectedSlot == slot)
                    Button {
                        if slot == .FILL { vm.triggerFill() } else { vm.selectSlot(slot) }
                    } label: {
                        Text(slot.chipLabel)
                            .font(.system(size: 11, weight: active ? .bold : .medium))
                            .foregroundColor(active ? CowColors.onAccent : CowColors.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(active ? CowColors.accentGreen : Color.clear)
                            .cornerRadius(5)
                    }
                }

                Spacer()

                Button { vm.toggleMetronome() } label: {
                    Image(systemName: "metronome")
                        .font(.system(size: 14))
                        .foregroundColor(vm.metronomeEnabled ? CowColors.accentGreen : CowColors.textSecondary)
                        .frame(width: 28, height: 28)
                }

                Button { vm.toggleLiveRecord() } label: {
                    Circle()
                        .fill(vm.liveRecordEnabled ? CowColors.accentRed : CowColors.textMuted)
                        .frame(width: 11, height: 11)
                        .frame(width: 26, height: 28)
                }

                // Pad Grid Layout Picker (4x3, 3x4, 2x4, 2x2, 1x1, etc.)
                Menu {
                    ForEach(PadGridLayout.allCases) { layout in
                        Button {
                            vm.setPadGridLayout(layout)
                        } label: {
                            HStack {
                                Text(layout.label)
                                if layout == vm.padGridLayout {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Text(vm.padGridLayout.label)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(CowColors.accentGreen)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(CowColors.surfaceCard)
                        .cornerRadius(5)
                }

                // Edit Pads Mode toggle
                Button { editMode.toggle() } label: {
                    Image(systemName: editMode ? "checkmark" : "pencil")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(editMode ? CowColors.onAccent : CowColors.textSecondary)
                        .frame(width: 28, height: 26)
                        .background(editMode ? CowColors.accentGreen : CowColors.surfaceCard)
                        .cornerRadius(5)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(CowColors.surfacePanel)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(CowColors.borderSubtle, lineWidth: 1))
            .cornerRadius(6)

            // Bank pager when grid layout shows fewer than 12 pads
            if totalPages > 1 {
                HStack {
                    Button { vm.stepPadGridPage(-1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(CowColors.textPrimary)
                            .frame(width: 32, height: 24)
                    }
                    Spacer()
                    Text("BANK \(min(vm.padGridPage, totalPages - 1) + 1) / \(totalPages)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(CowColors.accentGreen)
                    Spacer()
                    Button { vm.stepPadGridPage(1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(CowColors.textPrimary)
                            .frame(width: 32, height: 24)
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 28)
                .background(CowColors.surfacePanel)
                .cornerRadius(6)
            }

            // Configurable dark charcoal pad grid
            GeometryReader { geo in
                let cols = vm.padGridLayout.cols
                let rows = vm.padGridLayout.rows
                let spacing: CGFloat = 6
                let padW = max(20, (geo.size.width - spacing * CGFloat(cols - 1)) / CGFloat(cols))
                let padH = max(20, (geo.size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows))

                VStack(spacing: spacing) {
                    ForEach(0..<rows, id: \.self) { r in
                        HStack(spacing: spacing) {
                            ForEach(0..<cols, id: \.self) { c in
                                let idx = r * cols + c
                                if idx < visibleInstruments.count {
                                    let inst = visibleInstruments[idx]
                                    DrumPadTile(
                                        instrument: inst,
                                        config: vm.padConfigs[inst] ?? PadConfig(chokeGroup: inst.chokeGroup, midiInputNote: inst.gmNote),
                                        editMode: editMode,
                                        isFlashing: vm.lastFlashedPad == inst && vm.padFlashNonce > 0,
                                        flashNonce: vm.padFlashNonce,
                                        width: padW,
                                        height: padH,
                                        onTrigger: { vel in
                                            if editMode {
                                                editingPad = inst
                                            } else {
                                                vm.triggerPad(inst, velocity: vel)
                                            }
                                        }
                                    )
                                } else {
                                    Color.clear.frame(width: padW, height: padH)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(6)
        .sheet(item: $editingPad) { inst in
            PadSettingsSheet(instrument: inst)
                .environmentObject(vm)
                .presentationDetents([.medium, .large])
        }
    }
}

private struct DrumPadTile: View {
    let instrument: DrumInstrument
    let config: PadConfig
    let editMode: Bool
    let isFlashing: Bool
    let flashNonce: Int
    let width: CGFloat
    let height: CGFloat
    let onTrigger: (Float) -> Void

    @State private var isPressed = false

    private var iconSize: CGFloat {
        min(max(min(width, height) * 0.28, 22), 48)
    }

    var body: some View {
        let active = isPressed
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 6) {
                Image(systemName: instrument.sfSymbol)
                    .font(.system(size: iconSize, weight: .light))
                    .foregroundColor(active ? CowColors.accentGreen : CowColors.textPrimary)
                Text(instrument.shortName)
                    .font(.system(size: min(max(width * 0.14, 11), 18), weight: .bold))
                    .foregroundColor(active ? CowColors.accentGreen : CowColors.textSecondary)
                if let kitOv = config.kitOverride {
                    Text(kitOv.displayName)
                        .font(.system(size: 9))
                        .foregroundColor(CowColors.accentGreenDim)
                        .lineLimit(1)
                }
            }
            .frame(width: width, height: height)
            .background(active ? CowColors.accentGreen.opacity(0.18) : CowColors.surfacePad)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(
                        editMode ? CowColors.accentGreen.opacity(0.65) : (active ? CowColors.accentGreen : CowColors.borderSubtle),
                        lineWidth: (active || editMode) ? 1.5 : 1
                    )
            )
            .cornerRadius(8)

            if editMode {
                Image(systemName: "pencil")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(CowColors.accentGreen)
                    .padding(6)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isPressed {
                        isPressed = true
                        let yFrac = Float(min(max(value.location.y / max(height, 1), 0), 1))
                        let vel: Float = 0.72 + 0.28 * yFrac
                        onTrigger(vel)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                }
        )
    }
}

private struct PadSettingsSheet: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @Environment(\.dismiss) private var dismiss
    let instrument: DrumInstrument

    @State private var showAdvanced = false

    private var config: PadConfig {
        vm.padConfigs[instrument] ?? PadConfig(chokeGroup: instrument.chokeGroup, midiInputNote: instrument.gmNote)
    }

    private var currentNote: Int {
        config.soundGmNote ?? instrument.gmNote
    }

    private var currentSoundLabel: String {
        if let kit = config.kitOverride {
            return "\(currentNote). \(GmDrumCatalog.nameFor(currentNote)) (\(kit.displayName))"
        }
        return "\(currentNote). \(GmDrumCatalog.nameFor(currentNote))"
    }

    private var volume: Float {
        vm.mixer[instrument]?.volume ?? 0.85
    }

    var body: some View {
        VStack(spacing: 14) {
            // Header: title + audition + reset + close
            HStack {
                Text("\(instrument.displayName) settings")
                    .font(.headline)
                    .foregroundColor(CowColors.textPrimary)
                Spacer()
                Button { vm.triggerPad(instrument, velocity: 0.92) } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundColor(CowColors.accentGreen)
                        .frame(width: 34, height: 34)
                }
                Button { vm.resetPadSound(instrument) } label: {
                    Image(systemName: "trash")
                        .foregroundColor(CowColors.textSecondary)
                        .frame(width: 34, height: 34)
                }
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .foregroundColor(CowColors.textSecondary)
                        .frame(width: 34, height: 34)
                }
            }

            // Main row: 1-tap all-kits category sound picker + velocity slider
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sound")
                        .font(.caption)
                        .foregroundColor(CowColors.textSecondary)
                    Menu {
                        Section("All \(instrument.displayName) Sounds") {
                            ForEach(BuiltInKit.allCases) { kit in
                                ForEach(instrument.categoryGmNotes, id: \.self) { gm in
                                    Button {
                                        vm.setPadSound(instrument, kit: kit, gmNote: gm)
                                    } label: {
                                        Text("\(gm). \(GmDrumCatalog.nameFor(gm)) · \(kit.displayName)")
                                    }
                                }
                            }
                        }
                        Section("Other GM Sounds") {
                            ForEach(GmDrumCatalog.all.filter { !instrument.categoryGmNotes.contains($0.note) }) { gm in
                                Button {
                                    vm.setPadGmSound(instrument, gmNote: gm.note)
                                } label: {
                                    Text("\(gm.note). \(gm.name)")
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(currentSoundLabel)
                                .font(.system(size: 13))
                                .foregroundColor(CowColors.textPrimary)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.caption)
                                .foregroundColor(CowColors.textSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(CowColors.surfaceCard)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(CowColors.borderSubtle, lineWidth: 1))
                        .cornerRadius(6)
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Velocity")
                            .font(.caption)
                            .foregroundColor(CowColors.textSecondary)
                        Spacer()
                        Text("\(Int((volume * 100).rounded()))%")
                            .font(.caption.monospacedDigit())
                            .foregroundColor(CowColors.accentGreen)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(volume) },
                            set: { val in vm.updateChannelMix(instrument) { $0.volume = Float(val) } }
                        ),
                        in: 0...1.4
                    )
                    .tint(CowColors.accentGreen)
                }
                .frame(maxWidth: .infinity)
            }

            // Collapsible Advanced section
            DisclosureGroup("Advanced (Choke, Pattern)", isExpanded: $showAdvanced) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Choke Group")
                        .font(.caption)
                        .foregroundColor(CowColors.textSecondary)
                    HStack(spacing: 6) {
                        ForEach([(0, "None"), (1, "Grp 1"), (2, "Grp 2"), (3, "Grp 3")], id: \.0) { grp, lbl in
                            Button {
                                vm.setPadChokeGroup(instrument, group: grp)
                            } label: {
                                Text(lbl)
                                    .font(.system(size: 11, weight: config.chokeGroup == grp ? .bold : .medium))
                                    .foregroundColor(config.chokeGroup == grp ? CowColors.onAccent : CowColors.textPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(config.chokeGroup == grp ? CowColors.accentGreen : CowColors.surfaceCard)
                                    .cornerRadius(6)
                            }
                        }
                    }

                    Text("Pattern (\(vm.selectedSlot.label))")
                        .font(.caption)
                        .foregroundColor(CowColors.textSecondary)
                    HStack(spacing: 6) {
                        Button("Every 4") { vm.fillPadEveryN(instrument, everyN: 4); dismiss() }
                            .buttonStyle(SmallActionChipStyle())
                        Button("Every 2") { vm.fillPadEveryN(instrument, everyN: 2); dismiss() }
                            .buttonStyle(SmallActionChipStyle())
                        Button("Humanize") { vm.humanizePadRow(instrument); dismiss() }
                            .buttonStyle(SmallActionChipStyle())
                        Button("Clear") { vm.clearPadRow(instrument); dismiss() }
                            .buttonStyle(SmallActionChipStyle())
                    }
                }
                .padding(.top, 6)
            }
            .tint(CowColors.accentGreen)
            .foregroundColor(CowColors.textSecondary)

            Spacer()
        }
        .padding(16)
        .background(CowColors.surfacePanel.ignoresSafeArea())
    }
}

private struct SmallActionChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(CowColors.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(CowColors.surfaceCard)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(CowColors.borderSubtle, lineWidth: 1))
            .cornerRadius(6)
    }
}
