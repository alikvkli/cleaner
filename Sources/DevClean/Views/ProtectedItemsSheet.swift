import SwiftUI
import AppKit

// MARK: - Korunan Öğeler

struct ProtectedItemsSheet: View {
    var viewModel: DashboardViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Korunan öğeler").font(.title.weight(.bold))
                Text("Temizle ekranı bunları önermez ve silmez. Listeden çıkardığın öğe sonraki taramada yeniden görünür.")
                    .foregroundStyle(.secondary)
            }
            if viewModel.protection.items.isEmpty {
                PanelHint(icon: "lock.open", title: "Korunan öğe yok", message: "Bir öğeye sağ tıklayıp koruyabilirsin.")
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(viewModel.protection.items) { row($0) }
                    }
                }
                .frame(maxHeight: .infinity)
            }
            PanelButton(title: "Bitti") { dismiss() }
                .keyboardShortcut(.defaultAction)
        }
        .padding(28)
        .frame(width: 480, height: 460)
    }

    private func row(_ item: ProtectedItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).lineLimit(1)
                if item.isFile {
                    Text((item.path as NSString).abbreviatingWithTildeInPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            Button("Korumayı Kaldır") { withAnimation { viewModel.unprotect(item) } }
                .buttonStyle(.borderless)
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .help(item.isFile ? item.path : item.name)
    }
}
