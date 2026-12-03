import SwiftUI

struct ModosView: View {
    @State private var selectedCategory: MockData.Mode.Category? = nil
    @State private var selectedMode: MockData.Mode? = nil

    private var filteredModes: [MockData.Mode] {
        guard let cat = selectedCategory else { return MockData.modes }
        return MockData.modes.filter { $0.category == cat }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: NyxelSpacing.lg) {
                header
                categoryPicker
                grid
                Spacer().frame(height: NyxelSpacing.xl)
            }
            .padding(.horizontal, NyxelSpacing.lg)
            .padding(.top, NyxelSpacing.lg)
        }
        .sheet(item: $selectedMode) { mode in ModeDetailSheet(mode: mode) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Elegir modo")
                .font(NyxelType.title)
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("\(filteredModes.count) modos disponibles")
                .font(NyxelType.caption)
                .foregroundStyle(NyxelPalette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NyxelSpacing.sm) {
                categoryChip(nil, label: "Todos", icon: "square.grid.2x2")
                ForEach(MockData.Mode.Category.allCases, id: \.self) { cat in
                    categoryChip(cat, label: cat.rawValue, icon: cat.icon)
                }
            }
        }
    }

    private func categoryChip(_ cat: MockData.Mode.Category?, label: String, icon: String) -> some View {
        let isSelected = selectedCategory == cat
        return Button {
            withAnimation(.spring(response: 0.35)) { selectedCategory = cat }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                Text(label).font(NyxelType.caption)
            }
            .foregroundStyle(isSelected ? NyxelPalette.deep : NyxelPalette.textSecondary)
            .padding(.horizontal, NyxelSpacing.md + 2)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(isSelected ? NyxelPalette.accent : NyxelPalette.surfaceHi)
            )
            .overlay(
                Capsule().stroke(isSelected ? .clear : NyxelPalette.border, lineWidth: 1)
            )
        }
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: NyxelSpacing.md), GridItem(.flexible(), spacing: NyxelSpacing.md)], spacing: NyxelSpacing.md) {
            ForEach(filteredModes) { mode in
                modeCard(mode)
            }
        }
    }

    private func modeCard(_ mode: MockData.Mode) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            selectedMode = mode
        } label: {
            VStack(alignment: .leading, spacing: NyxelSpacing.sm) {
                HStack {
                    ZStack {
                        Circle().fill(mode.category.color.opacity(0.2)).frame(width: 40, height: 40)
                        Image(systemName: mode.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(mode.category.color)
                    }
                    Spacer()
                    NyxelPill(text: mode.tier.displayName, color: mode.tier.color)
                }
                Text(mode.name)
                    .font(NyxelType.bodyBold)
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(mode.description)
                    .font(NyxelType.micro)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(NyxelSpacing.md + 2)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.lg)
                    .fill(NyxelPalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.lg)
                    .stroke(mode.category.color.opacity(0.25), lineWidth: 1)
            )
        }
    }
}

private struct ModeDetailSheet: View {
    let mode: MockData.Mode
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            NyxelBackground()
            VStack(spacing: NyxelSpacing.xl) {
                Capsule().fill(NyxelPalette.border).frame(width: 40, height: 4).padding(.top, 10)

                ZStack {
                    Circle().fill(mode.category.color.opacity(0.3)).frame(width: 140, height: 140)
                    Image(systemName: mode.icon)
                        .font(.system(size: 60, weight: .bold))
                        .foregroundStyle(mode.category.color)
                        .shadow(color: mode.category.color, radius: 20)
                }
                .padding(.top, NyxelSpacing.lg)

                VStack(spacing: NyxelSpacing.sm) {
                    Text(mode.name)
                        .font(NyxelType.display)
                        .foregroundStyle(NyxelPalette.textPrimary)
                    HStack(spacing: NyxelSpacing.sm) {
                        NyxelPill(text: mode.category.rawValue, icon: mode.category.icon, color: mode.category.color)
                        NyxelPill(text: mode.tier.displayName, icon: "star.fill", color: mode.tier.color)
                    }
                    Text(mode.description)
                        .font(NyxelType.subtitle)
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, NyxelSpacing.xl)
                }

                Spacer()

                VStack(spacing: NyxelSpacing.sm) {
                    NyxelButton(title: "Activar modo", icon: "bolt.fill") {
                        dismiss()
                    }
                    NyxelButton(title: "Cancelar", style: .ghost) { dismiss() }
                }
                .padding(.horizontal, NyxelSpacing.xl)
                .padding(.bottom, NyxelSpacing.xxl)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }
}
