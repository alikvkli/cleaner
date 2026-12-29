import Foundation

// MARK: - Kategori Registry

enum CategoryRegistry {

    /// Tüm temizleme kategorileri
    static let allCategories: [CleanCategory] = [
        NodeCategory(),
        FlutterCategory(),
        UnityCategory(),   // .NET'ten önce: Unity projelerindeki .csproj'lar obj/ eşleşmesini Unity'ye bıraksın
        GradleCategory(),
        AndroidCategory(),
        ComposerCategory(),
        PythonCategory(),
        RubyCategory(),
        DockerCategory(),
        RustCategory(),
        GoCategory(),
        DotNetCategory(),
        SwiftCategory(),
        MacOSCategory(),
        AICategory(),
        AppCacheCategory(),
        SystemCategory(),
        UserDataCategory()  // en sonda: diğer satırların kapsamadığı alanı hesaplar
    ]

    /// Kategori tipine göre bul
    static func category(for type: CategoryType) -> CleanCategory? {
        allCategories.first { $0.type == type }
    }
}
