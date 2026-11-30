import Foundation

// MARK: - Python Kategorisi

struct PythonCategory: CleanCategory {
    let type: CategoryType = .python

    var fixedTargets: [CleanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser

        return [
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/pip"),
                name: "pip cache",
                description: "pip paket indirme cache'i",
                riskLevel: .low,
                categoryType: .python
            ),
            CleanTarget(
                path: home.appendingPathComponent("Library/Caches/pypoetry"),
                name: "Poetry cache",
                description: "Poetry paket yöneticisi cache'i",
                riskLevel: .low,
                categoryType: .python
            )
        ]
    }

    var scanPatterns: [ScanPattern] {
        [
            ScanPattern(
                directoryName: "__pycache__",
                markerFile: nil,
                description: "Python bytecode cache dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".venv",
                markerFile: "./pyvenv.cfg",
                description: "Python virtual environment dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: "venv",
                markerFile: "./pyvenv.cfg",
                description: "Python virtual environment dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".tox",
                markerFile: "tox.ini",
                description: "tox test environment dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".mypy_cache",
                markerFile: nil,
                description: "mypy type checking cache",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".pytest_cache",
                markerFile: nil,
                description: "pytest cache dizinleri",
                riskLevel: .low
            ),
            ScanPattern(
                directoryName: ".ruff_cache",
                markerFile: nil,
                description: "ruff cache",
                riskLevel: .low
            )
        ]
    }
}
