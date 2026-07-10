import SwiftUI

struct LargeFilesView: View {
    var viewModel: DashboardViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            // Başlık ve Tara Butonu
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Büyük Dosya Yönetimi")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text("Masaüstü, İndirilenler ve Belgeler dizinlerindeki devasa dosyaları bulun")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                
                if !viewModel.isScanningLargeFiles {
                    Button(action: {
                        viewModel.startLargeFilesScan()
                    }) {
                        Label("Dosyaları Tara", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(24)
            
            Divider()
            
            if viewModel.isScanningLargeFiles {
                VStack(spacing: 16) {
                    ProgressView()
                        .progressViewStyle(.circular)
                    Text("Büyük dosyalar aranıyor...")
                        .foregroundStyle(.secondary)
                }
                .frame(maxHeight: .infinity)
            } else if viewModel.largeFilesScanComplete && viewModel.largeFiles.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 48))
                        .foregroundStyle(.green)
                    Text("Hiç Büyük Dosya Bulunmadı!")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Belirtilen klasörlerde 100 MB üzeri dosya kalmadı.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxHeight: .infinity)
            } else if !viewModel.largeFilesScanComplete {
                VStack(spacing: 16) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("Taramaya Başlayın")
                        .font(.headline)
                    Text("100 MB üzerindeki unutulmuş dosyaları listelemek için butonuna tıklayın.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 48)
                }
                .frame(maxHeight: .infinity)
            } else {
                // Sonuç Listesi
                List {
                    ForEach(viewModel.largeFiles) { item in
                        HStack(spacing: 12) {
                            Button(action: {
                                viewModel.toggleLargeFileSelection(item.id)
                            }) {
                                Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(item.isSelected ? .blue : .secondary)
                            }
                            .buttonStyle(.plain)
                            
                            Image(systemName: "doc.fill")
                                .font(.title2)
                                .foregroundStyle(.blue.opacity(0.8))
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                
                                Text(item.path.path)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            
                            Spacer()
                            
                            Text(item.formattedSize)
                                .font(.body.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.primary)
                            
                            // Finder'da Göster Butonu
                            Button(action: {
                                NSWorkspace.shared.selectFile(item.path.path, inFileViewerRootedAtPath: "")
                            }) {
                                Image(systemName: "arrow.right.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("Finder'da Göster")
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(ColorPalette.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                        )
                    }
                }
                .listStyle(.plain)
                
                // Alt Temizleme Bölümü
                let selectedFiles = viewModel.largeFiles.filter { $0.isSelected }
                let totalSelectedSize = selectedFiles.reduce(0) { $0 + $1.size }
                
                if !selectedFiles.isEmpty {
                    VStack(spacing: 0) {
                        Divider()
                        HStack {
                            Text("\(selectedFiles.count) dosya seçildi: \(ByteFormatter.format(totalSelectedSize))")
                                .font(.headline)
                            Spacer()
                            
                            Button(action: {
                                viewModel.cleanSelectedLargeFiles()
                            }) {
                                Label("Seçilenleri Sil", systemImage: "trash.fill")
                                    .font(.body.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                        }
                        .padding(16)
                        .background(ColorPalette.cardBackground)
                    }
                }
            }
        }
    }
}
