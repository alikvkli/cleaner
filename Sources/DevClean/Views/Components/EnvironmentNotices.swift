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

/// İzin verilmediği için bakılamayan klasörler
struct FolderAccessNotice: View {
    let paths: [String]

    var body: some View {
        if !paths.isEmpty {
            NoticeCard(
                icon: "lock.fill", title: "Okuma izni yok",
                message: paths.map { FileManager.default.displayName(atPath: $0) }.joined(separator: ", ")
                    + " okunamadı. Dosyalar ve Klasörler ayarından DevClean'e izin verip yeniden tara."
            ) {
                Button("Ayarları Aç") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") {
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
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.orange)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.callout.weight(.semibold))
                Text(message).font(.caption).foregroundStyle(.secondary)
                action.panelButton().controlSize(.small)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
