import SwiftUI

struct MixerView: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // Master FX Rack
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Master FX Rack")
                                .font(.headline)
                                .foregroundColor(CowColors.accentGreen)
                            Spacer()
                            Toggle("Bypass", isOn: Binding(
                                get: { vm.mixerEffects.bypass },
                                set: { val in vm.updateMixerEffects { $0.bypass = val } }
                            ))
                            .labelsHidden()
                            .tint(CowColors.accentGreen)
                        }

                        FxSliderRow(label: "Master Volume", value: Binding(
                            get: { Double(vm.mixerEffects.masterVolume) },
                            set: { v in vm.updateMixerEffects { $0.masterVolume = Float(v) } }
                        ), range: 0...1.25)

                        FxSliderRow(label: "Analog Drive", value: Binding(
                            get: { Double(vm.mixerEffects.drive) },
                            set: { v in vm.updateMixerEffects { $0.drive = Float(v) } }
                        ), range: 0...1.0)

                        FxSliderRow(label: "Filter Cutoff", value: Binding(
                            get: { Double(vm.mixerEffects.filterCutoff) },
                            set: { v in vm.updateMixerEffects { $0.filterCutoff = Float(v) } }
                        ), range: 0...1.0)

                        FxSliderRow(label: "Filter Resonance", value: Binding(
                            get: { Double(vm.mixerEffects.filterResonance) },
                            set: { v in vm.updateMixerEffects { $0.filterResonance = Float(v) } }
                        ), range: 0...0.92)

                        FxSliderRow(label: "BPM Ping-Pong Delay", value: Binding(
                            get: { Double(vm.mixerEffects.delayMix) },
                            set: { v in vm.updateMixerEffects { $0.delayMix = Float(v) } }
                        ), range: 0...1.0)

                        FxSliderRow(label: "Studio Reverb", value: Binding(
                            get: { Double(vm.mixerEffects.reverbMix) },
                            set: { v in vm.updateMixerEffects { $0.reverbMix = Float(v) } }
                        ), range: 0...1.0)
                    }
                    .padding(14)
                    .background(CowColors.surfacePanel)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(CowColors.borderSubtle, lineWidth: 1))
                    .cornerRadius(10)

                    // Per-Channel Drum Mixer
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Channels")
                            .font(.headline)
                            .foregroundColor(CowColors.textPrimary)

                        ForEach(DrumInstrument.allCases) { inst in
                            let ch = vm.mixer[inst] ?? ChannelMix()
                            HStack(spacing: 8) {
                                Text(inst.shortName)
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(CowColors.textPrimary)
                                    .frame(width: 44, alignment: .leading)

                                Slider(
                                    value: Binding(
                                        get: { Double(ch.volume) },
                                        set: { v in vm.updateChannelMix(inst) { $0.volume = Float(v) } }
                                    ),
                                    in: 0...1.4
                                )
                                .tint(CowColors.accentGreen)

                                Button {
                                    vm.updateChannelMix(inst) { $0.muted.toggle() }
                                } label: {
                                    Text("M")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(ch.muted ? .white : CowColors.textSecondary)
                                        .frame(width: 26, height: 26)
                                        .background(ch.muted ? CowColors.accentRed : CowColors.surfaceCard)
                                        .cornerRadius(5)
                                }

                                Button {
                                    vm.updateChannelMix(inst) { $0.solo.toggle() }
                                } label: {
                                    Text("S")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(ch.solo ? CowColors.onAccent : CowColors.textSecondary)
                                        .frame(width: 26, height: 26)
                                        .background(ch.solo ? CowColors.accentGreen : CowColors.surfaceCard)
                                        .cornerRadius(5)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .padding(14)
                    .background(CowColors.surfacePanel)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(CowColors.borderSubtle, lineWidth: 1))
                    .cornerRadius(10)
                }
                .padding(12)
            }
            .background(CowColors.bgDark)
            .navigationTitle("Mixer & Master FX")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(CowColors.accentGreen)
                }
            }
        }
    }
}

private struct FxSliderRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(spacing: 2) {
            HStack {
                Text(label)
                    .font(.caption)
                    .foregroundColor(CowColors.textSecondary)
                Spacer()
                Text("\(Int((value * 100).rounded()))%")
                    .font(.caption.monospacedDigit())
                    .foregroundColor(CowColors.accentGreen)
            }
            Slider(value: $value, in: range)
                .tint(CowColors.accentGreen)
        }
    }
}
