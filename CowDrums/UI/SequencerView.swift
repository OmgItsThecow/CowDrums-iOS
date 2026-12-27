import SwiftUI
import UniformTypeIdentifiers

struct SequencerView: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @State private var wavTargetInstrument: DrumInstrument? = nil
    @State private var showWavImporter = false
    @State private var exportedItem: ExportedFile? = nil

    private var pattern: StepPattern {
        vm.activePreset.patternFor(vm.selectedSlot)
    }

    var body: some View {
        VStack(spacing: 6) {
            // Slot + Step Length + Clear strip
            HStack(spacing: 6) {
                ForEach(PatternSlot.allCases) { slot in
                    let active = vm.selectedSlot == slot
                    Button {
                        vm.selectSlot(slot)
                    } label: {
                        Text(slot.label)
                            .font(.system(size: 11, weight: active ? .bold : .medium))
                            .foregroundColor(active ? CowColors.onAccent : CowColors.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(active ? CowColors.accentGreen : CowColors.surfaceCard)
                            .cornerRadius(6)
                    }
                }
                Spacer()
                Button {
                    vm.toggleBarLength()
                } label: {
                    Text("\(pattern.stepCount) STEPS")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(CowColors.accentGreen)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(CowColors.surfaceCard)
                        .cornerRadius(6)
                }
                Menu {
                    Button("Export WAV (2 bars)") {
                        if let url = vm.exportActivePatternWav(bars: 2) {
                            exportedItem = ExportedFile(url: url)
                        }
                    }
                    Button("Export MIDI (2 bars)") {
                        if let url = vm.exportActivePatternMidi(bars: 2) {
                            exportedItem = ExportedFile(url: url)
                        }
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14))
                        .foregroundColor(CowColors.accentGreen)
                        .padding(6)
                }
                Button {
                    vm.clearActiveSlot()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(CowColors.textSecondary)
                        .padding(6)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 6)

            // Step grid
            ScrollView(.vertical) {
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(spacing: 4) {
                        // Step numbers header
                        HStack(spacing: 3) {
                            Text("INST")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(CowColors.textMuted)
                                .frame(width: 52, alignment: .leading)
                            ForEach(0..<pattern.stepCount, id: \.self) { step in
                                let isPlayhead = vm.isPlaying && vm.playbackStep == step
                                Text("\(step + 1)")
                                    .font(.system(size: 9, weight: isPlayhead ? .bold : .regular, design: .monospaced))
                                    .foregroundColor(isPlayhead ? CowColors.accentGreen : (step % 4 == 0 ? CowColors.textPrimary : CowColors.textMuted))
                                    .frame(width: 24, height: 16)
                            }
                        }

                        ForEach(DrumInstrument.allCases) { inst in
                            HStack(spacing: 3) {
                                Menu {
                                    Button("Every 4 steps") { vm.fillPadEveryN(inst, everyN: 4) }
                                    Button("Every 2 steps") { vm.fillPadEveryN(inst, everyN: 2) }
                                    Button("Humanize") { vm.humanizePadRow(inst) }
                                    Button("Load WAV sample") {
                                        wavTargetInstrument = inst
                                        showWavImporter = true
                                    }
                                    Button("Clear row", role: .destructive) { vm.clearPadRow(inst) }
                                } label: {
                                    Text(inst.shortName)
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(CowColors.textPrimary)
                                        .frame(width: 52, height: 28, alignment: .leading)
                                        .contentShape(Rectangle())
                                }

                                ForEach(0..<pattern.stepCount, id: \.self) { step in
                                    let vel = pattern.velocityAt(inst, step: step)
                                    let isPlayhead = vm.isPlaying && vm.playbackStep == step
                                    let isDownbeat = step % 4 == 0
                                    Button {
                                        vm.cycleStep(inst, step: step)
                                    } label: {
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(stepColor(vel: vel, isDownbeat: isDownbeat))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 4)
                                                    .stroke(isPlayhead ? CowColors.accentGreen : Color.clear, lineWidth: 1.5)
                                            )
                                            .frame(width: 24, height: 28)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 12)
                }
            }
        }
        .fileImporter(
            isPresented: $showWavImporter,
            allowedContentTypes: [.wav],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result,
               let url = urls.first,
               let inst = wavTargetInstrument {
                vm.loadCustomWavSample(for: inst, from: url)
            }
        }
        .sheet(item: $exportedItem) { item in
            ActivityShareView(url: item.url)
        }
    }

    private func stepColor(vel: Int, isDownbeat: Bool) -> Color {
        switch vel {
        case StepVelocity.accent: return CowColors.accentGreen
        case StepVelocity.medium: return CowColors.accentGreen.opacity(0.65)
        case StepVelocity.soft: return CowColors.accentGreen.opacity(0.32)
        default: return isDownbeat ? CowColors.surfaceCard : CowColors.surfacePanel
        }
    }
}

private struct ExportedFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ActivityShareView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
