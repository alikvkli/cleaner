import SwiftUI

struct UninstallerView: View {
    var viewModel: DashboardViewModel
    @State private var searchText = ""
    
    var filteredApps: [InstalledApp] {
        if searchText.isEmpty {
            return viewModel.installedApps
        } else {
            return viewModel.installedApps.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // Sol Taraf: Uygulama Listesi
            VStack(spacing: 0) {
                // Arama Kutusu
                SearchField(text: $searchText, placeholder: "Uygulamalarda ara...")
                    .padding(12)
                
                Divider()
                
                if viewModel.isScanningApps {
                    VStack(spacing: 16) {
                        ProgressView()
                            .progressViewStyle(.circular)
                        Text("Yüklü uygulamalar taranıyor...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                } else if viewModel.installedApps.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "app.badge.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.secondary)
                        Text("Hiçbir uygulama bulunamadı.")
                            .font(.headline)
                        Button("Yeniden Tara") {
                            viewModel.startAppsScan()
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    List(filteredApps, selection: Binding(
                        get: { viewModel.selectedAppForUninstall },
                        set: { if let app = $0 { viewModel.selectAppForUninstall(app) } }
                    )) { app in
                        let isSelected = viewModel.selectedAppForUninstall?.id == app.id
                        HStack(spacing: 10) {
                            if let iconPath = app.iconPath,
                               let nsImage = NSImage(contentsOf: iconPath) {
                                Image(nsImage: nsImage)
                                    .resizable()
                                    .frame(width: 32, height: 32)
                            } else {
                                Image(systemName: "app.fill")
                                    .font(.title2)
                                    .foregroundStyle(isSelected ? .white : .secondary)
                                    .frame(width: 32, height: 32)
                                    .background(isSelected ? Color.white.opacity(0.2) : Color.secondary.opacity(0.1))
                                    .cornerRadius(6)
                            }
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(isSelected ? .white : .primary)
                                    .lineLimit(1)
                                
                                Text("v\(app.version) • \(app.formattedSize)")
                                    .font(.caption2)
                                    .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
                            }
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(isSelected ? .white : .secondary)
                        }
                        .padding(.vertical, 4)
                        .tag(app)
                    }
                    .listStyle(.sidebar)
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(width: 300)
            .background(Color(NSColor.textBackgroundColor))
            
            Divider()
            
            // Sağ Taraf: Uygulama Artıkları ve Detayları
            VStack(spacing: 0) {
                if let app = viewModel.selectedAppForUninstall {
                    // Uygulama Detay Kartı (Header)
                    HStack(spacing: 16) {
                        if let iconPath = app.iconPath,
                           let nsImage = NSImage(contentsOf: iconPath) {
                            Image(nsImage: nsImage)
                                .resizable()
                                .frame(width: 56, height: 56)
                        } else {
                            Image(systemName: "app.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(.secondary)
                                .frame(width: 56, height: 56)
                                .background(Color.secondary.opacity(0.1))
                                .cornerRadius(12)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(app.name)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.primary)
                            Text("Kimlik: \(app.bundleId)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("Sürüm: \(app.version)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(app.formattedSize)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.primary)
                            Text("uygulama boyutu")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(20)
                    .background(ColorPalette.cardBackground)
                    .cornerRadius(12)
                    .padding([.top, .horizontal], 16)
                    
                    Text("İlişkili Uygulama Artıkları")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 20)
                        .padding(.horizontal, 20)
                    
                    if viewModel.isScanningAppJunk {
                        VStack(spacing: 16) {
                            ProgressView()
                            Text("İlişkili dosyalar analiz ediliyor...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        // Artık Dosyaları Listesi
                        List {
                            ForEach(viewModel.appJunkItems) { junk in
                                HStack(spacing: 12) {
                                    Button(action: {
                                        viewModel.toggleAppJunkSelection(junk.id)
                                    }) {
                                        Image(systemName: junk.isSelected ? "checkmark.circle.fill" : "circle")
                                            .font(.title3)
                                            .foregroundStyle(junk.isSelected ? .red : .secondary)
                                    }
                                    .buttonStyle(.plain)
                                    
                                    // Dinamik İkon
                                    let iconDetails = getJunkIcon(for: junk.path.path)
                                    Image(systemName: iconDetails.icon)
                                        .font(.title3)
                                        .foregroundStyle(iconDetails.color)
                                        .frame(width: 28, height: 28)
                                        .background(iconDetails.color.opacity(0.1))
                                        .cornerRadius(6)
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(junk.name)
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.primary)
                                        Text(junk.path.path)
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    
                                    Spacer()
                                    
                                    Text(junk.formattedSize)
                                        .font(.body.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(.primary)
                                }
                                .padding(8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(ColorPalette.cardBackground)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.primary.opacity(0.04), lineWidth: 1)
                                )
                            }
                        }
                        .listStyle(.plain)
                        
                        // Alt Silme Bölümü (Widget/Toolbar)
                        let selectedJunk = viewModel.appJunkItems.filter { $0.isSelected }
                        let totalSize = selectedJunk.reduce(0) { $0 + $1.size }
                        
                        VStack(spacing: 0) {
                            Divider()
                            HStack {
                                Text("\(selectedJunk.count) öge seçildi: \(ByteFormatter.format(totalSize))")
                                    .font(.headline)
                                Spacer()
                                
                                Button(action: {
                                    viewModel.uninstallSelectedApp()
                                }) {
                                    Label("Uygulamayı Temizle", systemImage: "trash.fill")
                                        .font(.body.weight(.semibold))
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                                .disabled(selectedJunk.isEmpty)
                            }
                            .padding(16)
                            .background(ColorPalette.cardBackground)
                        }
                    }
                } else {
                    // Seçilmemiş Durum
                    VStack(spacing: 16) {
                        Image(systemName: "app.badge")
                            .font(.system(size: 64))
                            .foregroundStyle(.secondary)
                        Text("Temizlemek İstediğiniz Uygulamayı Seçin")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)
                        Text("Sol taraftaki listeden bir uygulama seçerek sistem genelindeki artık ve önbellek dosyalarını taratabilirsiniz.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 48)
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            if viewModel.installedApps.isEmpty {
                viewModel.startAppsScan()
            }
        }
    }
    
    // Klasör tipine göre ikon ve renk tayini
    private func getJunkIcon(for path: String) -> (icon: String, color: Color) {
        let lower = path.lowercased()
        if lower.contains("/application support") {
            return ("folder.badge.gearshape", .orange)
        } else if lower.contains("/caches") {
            return ("archivebox.fill", .purple)
        } else if lower.contains("/preferences") {
            return ("doc.plaintext.fill", .blue)
        } else if lower.contains("/logs") {
            return ("doc.text.fill", .yellow)
        } else if lower.contains("/saved application state") {
            return ("clock.arrow.circlepath", .gray)
        } else if lower.hasSuffix(".app") {
            return ("app.fill", .red)
        }
        return ("folder.fill", .secondary)
    }
}

// Arama kutusu yardımcı görünümü
struct SearchField: View {
    @Binding var text: String
    let placeholder: String
    
    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
            if !text.isEmpty {
                Button(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(Color.primary.opacity(0.05))
        .cornerRadius(8)
    }
}
