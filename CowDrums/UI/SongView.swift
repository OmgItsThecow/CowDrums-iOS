import SwiftUI

struct SongView: View {
    @EnvironmentObject var vm: DrumMachineViewModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    vm.addCurrentToSong()
                } label: {
                    Label("Add Current (\(vm.activePreset.name))", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(CowColors.onAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CowColors.accentGreen)
                        .cornerRadius(8)
                }

                Spacer()

                Button {
                    if vm.isPlaying && vm.songMode {
                        vm.stopPlayback()
                    } else {
                        vm.playSong()
                    }
                } label: {
                    Label(vm.isPlaying && vm.songMode ? "Stop" : "Play Song", systemImage: vm.isPlaying && vm.songMode ? "stop.fill" : "play.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(CowColors.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(CowColors.surfaceCard)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(CowColors.borderSubtle, lineWidth: 1))
                        .cornerRadius(8)
                }
                .disabled(vm.songSections.isEmpty)
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            if vm.songSections.isEmpty {
                Spacer()
                Text("No song sections yet.\nTap \"Add Current\" to build an arrangement.")
                    .font(.subheadline)
                    .foregroundColor(CowColors.textMuted)
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                List {
                    ForEach(Array(vm.songSections.enumerated()), id: \.element.id) { idx, sec in
                        let active = vm.songMode && vm.isPlaying && vm.activeSongSectionIndex == idx
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(idx + 1). \(sec.presetName)")
                                    .font(.system(size: 14, weight: active ? .bold : .medium))
                                    .foregroundColor(active ? CowColors.accentGreen : CowColors.textPrimary)
                                Text("\(sec.slot.label) · \(sec.bars) bars\(sec.playFillOnLastBar ? " · Fill" : "")")
                                    .font(.caption)
                                    .foregroundColor(CowColors.textSecondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                vm.removeSongSection(id: sec.id)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundColor(CowColors.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                        .listRowBackground(active ? CowColors.surfaceCard : CowColors.surfacePanel)
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
    }
}
