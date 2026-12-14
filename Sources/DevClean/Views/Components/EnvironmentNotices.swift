import SwiftUI

// MARK: - Ortam Uyarıları
// Taramanın eksik kalmasına yol açan durumları sessizce geçmek yerine gösterir.

struct DockerNotice: View {
    var viewModel: DashboardViewModel

    var body: some View {
        if case .stopped(let size) = viewModel.dockerStatus {
            NoticeCard(
                icon: "shippingbox", title: "Docker kapalı olduğu için taranamadı",
                message: viewModel.dockerStartFailed
                    ? "Docker başlatılamadı. Docker Desktop'ı elle açıp yeniden tara."
                    : "Docker diski \(ByteFormatter.format(size)) yer kaplıyor. Kullanılmayan image ve önbellekleri görmek için Docker çalışmalı."
            ) {
                Button(viewModel.isStartingDocker ? "Başlatılıyor…" : "Docker'ı Başlat ve Tara") { viewModel.startDockerAndScan() }
                    .disabled(viewModel.isStartingDocker)
            }
        }
    }
}

struct DiskAccessNotice: View {
    var viewModel: DashboardViewModel

    var body: some View {
        if !viewModel.hasFullDiskAccess {
            NoticeCard(
                icon: "lock", title: "Tam Disk Erişimi verilmemiş",
                message: "Çöp Kutusu, Safari ve Mail gibi korumalı klasörler okunamıyor. İzni verdikten sonra uygulamayı yeniden aç."
            ) {
                Button("Ayarları Aç") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }
}

private struct NoticeCard<Action: View>: View {
    let icon: String
    let title: String
    let message: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").font(.title2).symbolRenderingMode(.multicolor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            action
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(ColorPalette.cardBackground))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(ColorPalette.separator, lineWidth: 0.5))
    }
}
