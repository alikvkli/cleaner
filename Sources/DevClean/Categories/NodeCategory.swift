import Foundation

// MARK: - Node.js / npm Kategorisi

struct NodeCategory: CleanCategory {
    let type: CategoryType = .node

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent(".npm/_cacache"),
                name: "npm cache",
                description: "npm paket yöneticisinin indirme cache'i",
                riskLevel: .low,
                categoryType: .node
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/Yarn"),
                name: "Yarn cache",
                description: "Yarn paket yöneticisinin cache dizini",
                riskLevel: .low,
                categoryType: .node
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/pnpm/store"),
                name: "pnpm store",
                description: "pnpm content-addressable store",
                riskLevel: .low,
                categoryType: .node
            ),
            CleanTarget(
                path: home.appendingPathComponent(".node-gyp"),
                name: "node-gyp cache",
                description: "Native modül derleme cache'i",
                riskLevel: .low,
                categoryType: .node
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "node_modules",
                markerFile: "package.json",
                description: "npm/yarn/pnpm bağımlılık dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".next",
                markerFile: "next.config.js|next.config.mjs|next.config.ts",
                description: "Next.js build çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".nuxt",
                markerFile: "nuxt.config.ts|nuxt.config.js",
                description: "Nuxt.js build çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".turbo",
                markerFile: "package.json",
                description: "Turborepo cache",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".parcel-cache",
                markerFile: "package.json",
                description: "Parcel cache",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".svelte-kit",
                markerFile: "package.json",
                description: "SvelteKit çıktıları",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".angular/cache",
                markerFile: "angular.json",
                description: "Angular cache",
                riskLevel: .low
            )
        ]
    }
}
