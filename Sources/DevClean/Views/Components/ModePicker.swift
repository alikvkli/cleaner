import SwiftUI

/// Sekme içi görünüm seçici. Üstteki bölüm seçiciyle aynı dil: gri kapsül, vurgu rengi yok.
struct ModePicker<Mode: Hashable & CaseIterable & RawRepresentable>: View where Mode.RawValue == String, Mode.AllCases: RandomAccessCollection {
    @Binding var selection: Mode

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Mode.allCases, id: \.self) { mode in
                let isSelected = selection == mode
                Button { selection = mode } label: {
                    Text(mode.rawValue)
                        .font(.callout.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(isSelected ? 0.1 : 0), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.primary.opacity(0.05), in: Capsule())
        .padding(.top, 8)
    }
}
