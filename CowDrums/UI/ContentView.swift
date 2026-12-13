import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @State private var selectedMode: CowMode = .pads
    @State private var showBpmSheet = false
    @State private var showKitSheet = false
    @State private var showMixerSheet = false

    var body: some View {
        VStack(spacing: 0) {
            // Top Transport Bar
            HStack(spacing: 8) {
                Text(vm.activePreset.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(CowColors.textPrimary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Divider()
                    .frame(height: 26)
                    .overlay(CowColors.borderSubtle)

                Button {
                    vm.togglePlay()
                } label: {
                    Image(systemName: vm.isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(vm.isPlaying ? CowColors.accentGreen : CowColors.textPrimary)
                        .frame(width: 36, height: 36)
                }

                Button {
                    showBpmSheet = true
                } label: {
                    VStack(spacing: 0) {
                        Text("BPM")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(CowColors.textSecondary)
                        Text("\(vm.bpm)")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(CowColors.accentGreen)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(CowColors.surfaceCard)
                    .cornerRadius(6)
                }

                Button {
                    showKitSheet = true
                } label: {
                    Image(systemName: "waveform")
                        .font(.system(size: 18))
                        .foregroundColor(CowColors.textPrimary)
                        .frame(width: 34, height: 34)
                }

                Button {
                    showMixerSheet = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 18))
                        .foregroundColor(showMixerSheet ? CowColors.accentGreen : CowColors.textPrimary)
                        .frame(width: 34, height: 34)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 50)
            .background(CowColors.surfacePanel)

            Divider().overlay(CowColors.borderSubtle)

            // Compact full-width horizontal 5-mode navigation strip (matches Android/Desktop)
            HStack(spacing: 4) {
                ForEach(CowMode.allCases) { mode in
                    let active = selectedMode == mode
                    Button {
                        selectedMode = mode
                    } label: {
                        Image(systemName: mode.sfSymbol)
                            .font(.system(size: 18, weight: active ? .bold : .medium))
                            .foregroundColor(active ? CowColors.onAccent : CowColors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(active ? CowColors.accentGreen : Color.clear)
                            .cornerRadius(6)
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(CowColors.surfacePanel)

            Divider().overlay(CowColors.borderSubtle)

            // Active Mode Screen
            Group {
                switch selectedMode {
                case .presets:
                    PresetsView()
                case .pads:
                    PerformView(onOpenKitPicker: { showKitSheet = true })
                case .sequencer:
                    SequencerView()
                case .bass:
                    BassView()
                case .song:
                    SongView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CowColors.bgDark)
        }
        .background(CowColors.bgDark.ignoresSafeArea())
        .sheet(isPresented: $showBpmSheet) {
            BpmSwingSheet()
                .environmentObject(vm)
                .presentationDetents([.height(290)])
        }
        .sheet(isPresented: $showKitSheet) {
            KitPickerSheet()
                .environmentObject(vm)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showMixerSheet) {
            MixerView()
                .environmentObject(vm)
                .presentationDetents([.large])
        }
    }
}

private struct BpmSwingSheet: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Tempo & Swing")
                    .font(.headline)
                    .foregroundColor(CowColors.textPrimary)
                Spacer()
                Button("Done") { dismiss() }
                    .foregroundColor(CowColors.accentGreen)
            }

            HStack(spacing: 14) {
                Button {
                    vm.setBpm(vm.bpm - 1)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title2)
                        .foregroundColor(CowColors.textPrimary)
                }
                Text("\(vm.bpm) BPM")
                    .font(.system(size: 24, weight: .bold, design: .monospaced))
                    .foregroundColor(CowColors.accentGreen)
                    .frame(minWidth: 110)
                Button {
                    vm.setBpm(vm.bpm + 1)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundColor(CowColors.textPrimary)
                }
                Spacer()
                Button {
                    vm.tapTempo()
                } label: {
                    Text("TAP")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(CowColors.onAccent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(CowColors.accentGreen)
                        .cornerRadius(8)
                }
            }

            Slider(
                value: Binding(
                    get: { Double(vm.bpm) },
                    set: { vm.setBpm(Int($0.rounded())) }
                ),
                in: 40...240
            )
            .tint(CowColors.accentGreen)

            HStack {
                Text("Swing")
                    .font(.subheadline)
                    .foregroundColor(CowColors.textSecondary)
                Spacer()
                Text("\(Int((vm.swing * 100).rounded()))%")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(CowColors.accentGreen)
            }
            Slider(
                value: Binding(
                    get: { Double(vm.swing) },
                    set: { vm.setSwing(Float($0)) }
                ),
                in: 0...0.70
            )
            .tint(CowColors.accentGreen)

            Spacer()
        }
        .padding(18)
        .background(CowColors.surfacePanel.ignoresSafeArea())
    }
}

private struct KitPickerSheet: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(BuiltInKit.allCases) { kit in
                    Button {
                        vm.selectBuiltInKit(kit)
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(kit.sf2Preset). \(kit.displayName)")
                                    .font(.system(size: 15, weight: kit == vm.activeKit ? .bold : .medium))
                                    .foregroundColor(kit == vm.activeKit ? CowColors.accentGreen : CowColors.textPrimary)
                                Text(kit.subtitle)
                                    .font(.system(size: 12))
                                    .foregroundColor(CowColors.textSecondary)
                            }
                            Spacer()
                            if kit == vm.activeKit {
                                Image(systemName: "checkmark")
                                    .foregroundColor(CowColors.accentGreen)
                            }
                        }
                    }
                    .listRowBackground(CowColors.surfaceCard)
                }
            }
            .scrollContentBackground(.hidden)
            .background(CowColors.bgDark)
            .navigationTitle("Drum Kits")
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
