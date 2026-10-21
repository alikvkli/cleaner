import SwiftUI

// MARK: - Sistem Artıkları Ekranı

struct SystemJunkView: View {
    var viewModel: DashboardViewModel
    @State private var confirmClean = false

    private var selected: [JunkItem] { viewModel.selectedJunkItems }
    private var selectedSize: Int64 { selected.reduce(0) { $0 + $1.size } }
    private var deletesPermanently: Bool { selected.contains { !$0.group.movesToTrash } }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            if !selected.isEmpty { footer }
        }
        .confirmationDialog(
            "\(selected.count) öğe temizlensin mi?",
            isPresented: $confirmClean
        ) {
            Button("Temizle (\(ByteFormatter.format(selectedSize)))", role: .destructive) {
                viewModel.cleanSelectedJunk()
            }
        } message: {
            Text(deletesPermanently
                 ? "Kayıt dosyaları, tarayıcı önbellekleri ve anlık görüntüler kalıcı olarak temizlenir. Kurulum dosyaları ve diğer öğeler Çöp Kutusu'na taşınır."
                 : "Öğeler Çöp Kutusu'na taşınır; alan, Çöp Kutusu'nu boşalttığında açılır.")
        }
    }

    // MARK: Başlık

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Sistem Artıkları")
                    .font(.title2.weight(.semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !viewModel.isScanningJunk {
                Button(viewModel.junkScanComplete ? "Yeniden Tara" : "Tara") {
                    viewModel.startJunkScan()
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private var subtitle: String {
        if viewModel.junkScanComplete, !viewModel.junkItems.isEmpty {
            let total = viewModel.junkItems.reduce(0) { $0 + $1.size }
            return "\(viewModel.junkItems.count) öğe • \(ByteFormatter.format(total))"
        }
        return "Silinmiş uygulamalardan kalanlar, eski kayıtlar ve kurulum dosyaları"
    }

    // MARK: İçerik

    @ViewBuilder
    private var content: some View {
        if viewModel.isScanningJunk {
            VStack(spacing: 12) {
                ProgressView()
                Text("Taranıyor…").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if !viewModel.junkScanComplete {
            placeholder(title: "Henüz taranmadı",
                        message: "Tara'ya basarak artık dosyaları bul. Hiçbir şey sen onaylamadan silinmez.")
        } else if viewModel.junkItems.isEmpty {
            placeholder(title: "Artık dosya bulunamadı", message: "Sisteminde temizlenecek bir şey yok.")
        } else {
            list
        }
    }

    private func placeholder(title: String, message: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 340)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var list: some View {
        List {
            ForEach(JunkGroup.allCases) { group in
                let items = viewModel.junkItems.filter { $0.group == group }.sorted { $0.size > $1.size }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in row(item) }
                    } header: {
                        groupHeader(group, items: items)
                    }
                }
            }
        }
        .listStyle(.inset)
    }

    private func groupHeader(_ group: JunkGroup, items: [JunkItem]) -> some View {
        let allSelected = items.allSatisfy(\.isSelected)
        let total = items.reduce(0) { $0 + $1.size }
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(group.title).font(.headline)
                Text(group.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textCase(nil)
            }
            Spacer()
            Text(ByteFormatter.format(total))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
            Button(allSelected ? "Seçimi Kaldır" : "Tümünü Seç") {
                viewModel.toggleJunkGroup(group)
            }
            .buttonStyle(.link)
            .font(.caption)
        }
        .padding(.vertical, 4)
    }

    private func row(_ item: JunkItem) -> some View {
        HStack(spacing: 10) {
            Toggle("", isOn: Binding(
                get: { item.isSelected },
                set: { _ in viewModel.toggleJunk(item.id) }
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(item.formattedSize)
                .font(.body.monospacedDigit())

            if item.group != .timeMachine {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([item.path])
                } label: {
                    Image(systemName: "magnifyingglass.circle")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Finder'da Göster")
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture { viewModel.toggleJunk(item.id) }
    }

    // MARK: Alt çubuk

    private var footer: some View {
        VStack(spacing: 0) {
            Divider()
            HStack {
                Text("\(selected.count) öğe seçili • \(ByteFormatter.format(selectedSize))")
                    .font(.subheadline)
                Spacer()
                Button("Temizle") { confirmClean = true }
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
    }
}
