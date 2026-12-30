import SwiftUI

struct IconButton: View {
    let symbol: String
    let label: String
    let tint: Color?
    let action: () -> Void
    @State private var isHovered = false

    init(_ symbol: String, _ label: String, tint: Color? = nil, action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isHovered && tint != nil ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                .frame(width: 24, height: 24)
                .background(isHovered ? AnyShapeStyle(tint ?? .primary.opacity(0.12)) : AnyShapeStyle(.clear), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}

struct PillButton: View {
    let title: String
    let isDestructive: Bool
    let action: () -> Void
    @State private var isHovered = false

    init(_ title: String, isDestructive: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isDestructive = isDestructive
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isDestructive ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(fill, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }

    private var fill: Color {
        isDestructive ? .red.opacity(isHovered ? 1 : 0.88) : .primary.opacity(isHovered ? 0.16 : 0.08)
    }
}

struct KillButton: View {
    let label: String
    let isStopping: Bool
    let action: () -> Void

    var body: some View {
        if isStopping {
            ProgressView().controlSize(.small).frame(width: 24, height: 24)
        } else {
            IconButton("xmark", label, tint: .red, action: action)
        }
    }
}

struct KillPrompt: View {
    let question: String
    let confirm: String
    @Binding var isAsking: Bool
    let kill: () async -> Void

    var body: some View {
        Text(question).font(.system(size: 12)).lineLimit(1)
        Spacer(minLength: 8)
        PillButton("Cancel") { isAsking = false }
        PillButton(confirm, isDestructive: true) {
            isAsking = false
            Task { await kill() }
        }
    }
}

struct Tag: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(.primary.opacity(0.08), in: .capsule)
            .fixedSize()
    }
}

struct AppLabel: View {
    let app: CodingApp

    var body: some View {
        Label { Text(app.name) } icon: { Image(nsImage: app.icon) }
            .labelStyle(.titleAndIcon)
    }
}

extension View {
    func plainMenu() -> some View {
        menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }

    func rowBackground(isHovered: Bool) -> some View {
        padding(.leading, 10)
            .padding(.trailing, 6)
            .padding(.vertical, 5)
            .background(.primary.opacity(isHovered ? 0.08 : 0), in: .rect(cornerRadius: 8))
    }
}
