import SwiftUI

// MARK: - Sistem Durumu
// Temizlik akışının parçası olmadığı için araç çubuğundan açılır; ölçüm yalnızca açıkken yapılır.

struct SystemStatusPopover: View {
    var viewModel: DashboardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            gauge("İşlemci", "cpu", viewModel.cpuUsage, "Anlık kullanım")
            gauge(
                "Bellek", "memorychip", viewModel.ramStats?.usagePercentage,
                viewModel.ramStats.map {
                    "\(ByteFormatter.format(Int64($0.used))) / \(ByteFormatter.format(Int64($0.total)))"
                } ?? "Ölçülüyor…"
            )
            gauge(
                "Depolama", "internaldrive", viewModel.diskStats?.usagePercentage,
                viewModel.diskStats.map { "\(ByteFormatter.format($0.free)) boş" } ?? "Ölçülüyor…"
            )
        }
        .padding(20)
        .frame(width: 280)
        .onAppear { viewModel.startPerformanceMonitoring() }
        .onDisappear { viewModel.stopPerformanceMonitoring() }
    }

    private func gauge(_ title: String, _ icon: String, _ value: Double?, _ detail: String) -> some View {
        let ratio = min(max(value ?? 0, 0), 1)
        let tint: Color = ratio > 0.9 ? .red : (ratio > 0.75 ? .orange : .accentColor)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: icon).font(.callout.weight(.medium))
                Spacer()
                Text(value == nil ? "—" : "%\(Int((ratio * 100).rounded()))")
                    .font(.callout.monospacedDigit())
            }
            SizeBarView(ratio: ratio, color: tint)
            Text(detail)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .animation(.easeOut(duration: 0.4), value: ratio)
        .accessibilityElement(children: .combine)
    }
}
