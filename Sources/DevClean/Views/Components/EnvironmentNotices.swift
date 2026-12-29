import SwiftUI

// MARK: - Ortam Uyarıları
// Taramanın eksik kalmasına yol açan durumları sessizce geçmek yerine gösterir.

struct DockerNotice: View {
    var viewModel: DashboardViewModel

    var body: some View {
        if case .stopped(let size) = viewModel.dockerStatus {
            NoticeCard(
                icon: "shippingbox.fill", title: "Docker kapalı olduğu için taranamadı",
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
                icon: "lock.fill", title: "Tam Disk Erişimi verilmemiş",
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
        GlassCard(tint: .orange) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(.orange)
                    .frame(width: 38, height: 38)
                    .background(Color.orange.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                action.panelButton()
            }
        }
    }
}
