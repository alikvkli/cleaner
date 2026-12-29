import SwiftUI
import AppKit

// MARK: - Yerel Onay Kutusu (NSButton, karışık durum destekli)

enum CheckState { case on, off, mixed }

struct NativeCheckbox: NSViewRepresentable {
    let state: CheckState
    var isEnabled = true
    var label = ""
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(checkboxWithTitle: "", target: context.coordinator, action: #selector(Coordinator.tap(_:)))
        button.allowsMixedState = true
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        context.coordinator.state = state.nsState
        button.state = state.nsState
        button.isEnabled = isEnabled
        button.setAccessibilityLabel(label)
    }

    final class Coordinator: NSObject {
        var action: () -> Void = {}
        var state: NSControl.StateValue = .off

        @objc func tap(_ sender: NSButton) {
            // Durumu model belirler; NSButton'ın kendi döngüsü geri alınır
            sender.state = state
            action()
        }
    }
}

private extension CheckState {
    var nsState: NSControl.StateValue {
        switch self {
        case .on: return .on
        case .off: return .off
        case .mixed: return .mixed
        }
    }
}

// MARK: - Yerel arama alanı (NSSearchField)

struct NativeSearchField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = placeholder
        field.controlSize = .large
        field.delegate = context.coordinator
        field.sendsSearchStringImmediately = true
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        if field.stringValue != text { field.stringValue = text }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        func controlTextDidChange(_ note: Notification) {
            if let field = note.object as? NSSearchField { text.wrappedValue = field.stringValue }
        }
    }
}
