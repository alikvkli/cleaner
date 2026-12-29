# DevClean — Feature Benchmark & Roadmap

Karşılaştırma: CleanMyMac, DevCleaner for Xcode, Pearcleaner/AppCleaner, DaisyDisk, OnyX, Mole (CLI), Stats.

## Benchmark matrisi

| Özellik | DevClean | CleanMyMac | DevCleaner | Pearcleaner | DaisyDisk | Mole |
|---|---|---|---|---|---|---|
| Geliştirici cache'leri (node, gradle, pip…) | ✅ | ❌ | Sadece Xcode | ❌ | ❌ | ✅ |
| Proje taraması (node_modules vb.) | ✅ | ❌ | ❌ | ❌ | ❌ | ✅ |
| Uygulama kaldırıcı | ✅ | ✅ | ❌ | ✅ | ❌ | ✅ |
| Disk görselleştirme (treemap/sunburst) | ❌ | ✅ | ❌ | ❌ | ✅ | ❌ |
| Dry-run / önizleme | Kısmi | ✅ | ✅ | ✅ | ❌ | ✅ |
| Çöp Kutusu'na taşıma (geri alınabilir) | ✅ (yeni) | ✅ | ✅ | ✅ | ✅ | ❌ |
| Zamanlanmış otomatik temizlik | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ |
| Menü çubuğu widget'ı | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ |
| Duplicate / benzer dosya bulucu | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ |
| Whitelist / hariç tutma | ❌ | ✅ | ✅ | ✅ | ❌ | ✅ |
| Xcode (unavailable simulators, old DeviceSupport) | Kısmi | ❌ | ✅ | ❌ | ❌ | ✅ |
| Ayarlar (dil, eşik, tarama klasörleri) | ❌ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Çok dilli (EN/TR) | ❌ (sadece TR) | ✅ | ✅ | ✅ | ✅ | ✅ |
| Açık kaynak / CLI | ❌ | ❌ | ✅ | ✅ | ❌ | ✅ |

## Önerilen roadmap (etki / efor)

### P0 — Güvenlik & güven (küçük efor)
1. **Whitelist / hariç tutma** (proje veya yol bazlı) — kullanıcı kontrolü.
2. **Dry-run özeti**: silmeden önce tam yol listesi + "Çöp Kutusu'na taşı" seçeneği.
3. **Tam Disk Erişimi tespiti**: izin yoksa kullanıcıyı yönlendiren banner (şu an sessizce "Silinemedi").

### P1 — Geliştirici odaklı değer (orta efor)
4. **Daha fazla ekosistem**: Rust (`target/`, `~/.cargo/registry`), Go (`~/go/pkg/mod`), .NET (`bin/obj`), Swift PM (`.build`), CocoaPods `Pods/`, Unity/Unreal, Conda, Bun/Deno.
5. **Xcode derin temizlik**: kullanılamayan simülatörler (`xcrun simctl delete unavailable`), eski DeviceSupport sürümleri, SwiftPM cache.
6. ✅ **Proje yaşı**: 6 aydır dokunulmamış projeler ayrı önerilir; ✅ **koruma listesi**: sağ tıkla bir daha önerilmez.
7. **Ayarlar ekranı**: tarama kökleri (~/Developer, ~/Projects), minimum boyut, dil.

### P2 — Ürün cilası (orta/büyük efor)
8. ✅ **Menü çubuğu widget'ı** (`MenuBarExtra`): CPU/RAM/disk + "Hızlı temizle".
9. ✅ **Disk görselleştirme** (treemap): Large Files görünümüne.
10. **Zamanlanmış temizlik** (`SMAppService` + haftalık bildirim), eşik aşılınca uyarı.
11. **Yerelleştirme** (`String Catalog`, EN/TR) ve Sparkle ile otomatik güncelleme, notarization.

### P3 — Opsiyonel
12. ✅ Duplicate dosya bulucu (hash tabanlı), ✅ benzer fotoğraflar, ✅ Homebrew `cleanup`, ✅ CLI (`devclean scan --json`).
13. ✅ Gönderilmemiş kod uyarısı, ✅ projeyi uyut / uyandır, ✅ portlar ve açılışta çalışanlar, ✅ Kısayollar.

## Kullanıcıya sunulan fark
Rakiplerin hiçbiri hem **proje bazlı** (node_modules, build) hem **global cache** hem **uygulama kaldırma**yı tek yerde, geliştirici diline göre sunmuyor. P1 maddeleri bu konumu güçlendirir.
