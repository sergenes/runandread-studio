//
//  ActionButton.swift
//  Run&Read Studio
//
//  Reusable button component with consistent styling
//

import SwiftUI

struct ActionButton: View {
    enum Style {
        case primary
        case secondary
        case destructive
    }

    let title: String
    let style: Style
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .padding(.horizontal, 16)
        }
        .buttonStyle(ActionButtonStyle(buttonStyle: style))
    }
}

private struct ActionButtonStyle: ButtonStyle {
    let buttonStyle: ActionButton.Style

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(backgroundColor(isPressed: configuration.isPressed))
            .foregroundColor(foregroundColor)
            .cornerRadius(8)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }

    private func backgroundColor(isPressed: Bool) -> Color {
        let base: Color
        switch buttonStyle {
        case .primary:
            base = .appAccent
        case .secondary:
            base = .appSurface
        case .destructive:
            base = .red
        }
        return isPressed ? base.opacity(0.8) : base
    }

    private var foregroundColor: Color {
        switch buttonStyle {
        case .primary, .destructive:
            return .white
        case .secondary:
            return .appPrimary
        }
    }
}

// MARK: - Previews

#Preview("Button Styles") {
    VStack(spacing: 20) {
        ActionButton(title: "Primary Button", style: .primary) {}
        ActionButton(title: "Secondary Button", style: .secondary) {}
        ActionButton(title: "Destructive Button", style: .destructive) {}
    }
    .padding()
    .frame(width: 300)
}

#Preview("Dark Mode") {
    VStack(spacing: 20) {
        ActionButton(title: "Primary Button", style: .primary) {}
        ActionButton(title: "Secondary Button", style: .secondary) {}
        ActionButton(title: "Destructive Button", style: .destructive) {}
    }
    .padding()
    .frame(width: 300)
    .preferredColorScheme(.dark)
}
