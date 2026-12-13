import SwiftUI

struct PresetsView: View {
    @EnvironmentObject var vm: DrumMachineViewModel
    @State private var selectedGenre: DrumGenre? = nil

    private var availableGenres: [DrumGenre] {
        let present = Set(vm.allPresets.map { $0.genre })
        return DrumGenre.allCases.filter { present.contains($0) }
    }

    private var filteredPresets: [DrumPreset] {
        guard let genre = selectedGenre else { return vm.allPresets }
        return vm.allPresets.filter { $0.genre == genre }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Genre filter chips (no search bar)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    GenreChip(label: "All (\(vm.allPresets.count))", active: selectedGenre == nil) {
                        selectedGenre = nil
                    }
                    ForEach(availableGenres) { genre in
                        GenreChip(label: genre.label, active: selectedGenre == genre) {
                            selectedGenre = genre
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
            .background(CowColors.surfacePanel)

            Divider().overlay(CowColors.borderSubtle)

            // Presets list
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(filteredPresets) { preset in
                        let isSelected = preset.id == vm.activePreset.id
                        Button {
                            vm.selectPreset(preset, autoPlay: true)
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(preset.name)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(isSelected ? CowColors.accentGreen : CowColors.textPrimary)
                                            .lineLimit(1)
                                        if !preset.subcategory.isEmpty {
                                            Text(preset.subcategory)
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundColor(CowColors.textSecondary)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(CowColors.bgDark)
                                                .cornerRadius(4)
                                        }
                                    }
                                    if !preset.description.isEmpty {
                                        Text(preset.description)
                                            .font(.system(size: 11))
                                            .foregroundColor(CowColors.textMuted)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("\(preset.bpm) BPM")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(isSelected ? CowColors.accentGreen : CowColors.textSecondary)
                                    Text(preset.timeSignature.label)
                                        .font(.system(size: 10))
                                        .foregroundColor(CowColors.textMuted)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(isSelected ? CowColors.surfaceCard : CowColors.surfacePanel)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? CowColors.accentGreen : CowColors.borderSubtle, lineWidth: 1)
                            )
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }
        }
    }
}

private struct GenreChip: View {
    let label: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 12, weight: active ? .bold : .medium))
                .foregroundColor(active ? CowColors.onAccent : CowColors.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(active ? CowColors.accentGreen : CowColors.surfaceCard)
                .cornerRadius(6)
        }
    }
}
