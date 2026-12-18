import SwiftUI

/// Monochrome high-contrast control palette:
/// - Default / unselected buttons & dropdowns: Solid white background, black text, black outline.
/// - Selected / active buttons & options: Solid black background, white text, with a white checkmark tick in front of the title.
public enum StelrimPalette {
    public static func controlBackground(isSelected: Bool = false) -> Color {
        isSelected ? .black : .white
    }

    public static func controlForeground(isSelected: Bool = false) -> Color {
        isSelected ? .white : .black
    }

    public static func controlBorder(isSelected: Bool = false) -> Color {
        isSelected ? .black : .black
    }
}

/// High-contrast button style:
/// - Default: White background, black text, black outline.
/// - Selected/Active: Black background, white text, with a white tick symbol in front of the title.
public struct StelrimHighContrastButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public var isSelected: Bool
    public var compact: Bool
    public var fullWidth: Bool

    public init(isSelected: Bool = false, compact: Bool = false, fullWidth: Bool = false) {
        self.isSelected = isSelected
        self.compact = compact
        self.fullWidth = fullWidth
    }

    public func makeBody(configuration: Configuration) -> some View {
        let bg = StelrimPalette.controlBackground(isSelected: isSelected)
        let fg = StelrimPalette.controlForeground(isSelected: isSelected)

        HStack(spacing: 6) {
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
            }
            configuration.label
        }
        .font(compact ? .callout.weight(.medium) : .body.weight(.medium))
        .foregroundStyle(fg)
        .padding(.horizontal, compact ? 10 : 14)
        .padding(.vertical, compact ? 5 : 7)
        .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: compact ? 26 : 30)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(bg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(StelrimPalette.controlBorder(isSelected: isSelected), lineWidth: 1.25)
        )
        .opacity(isEnabled ? (configuration.isPressed ? 0.82 : 1.0) : 0.45)
    }
}

/// Solid-white dropdown menu with black text and black outline.
public struct StelrimDropdownMenu<SelectionValue: Hashable>: View {
    public struct Option: Identifiable, Hashable {
        public let id: SelectionValue
        public let title: String

        public init(id: SelectionValue, title: String) {
            self.id = id
            self.title = title
        }
    }

    @Environment(\.isEnabled) private var isEnabled

    let options: [Option]
    @Binding var selection: SelectionValue
    var fullWidth: Bool = false

    public init(
        options: [Option],
        selection: Binding<SelectionValue>,
        fullWidth: Bool = false
    ) {
        self.options = options
        self._selection = selection
        self.fullWidth = fullWidth
    }

    private var currentTitle: String {
        options.first(where: { $0.id == selection })?.title ?? options.first?.title ?? ""
    }

    public var body: some View {
        Menu {
            ForEach(options) { option in
                Button {
                    selection = option.id
                } label: {
                    if option.id == selection {
                        Label(option.title, systemImage: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text(currentTitle)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                if fullWidth {
                    Spacer(minLength: 4)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(Color.black)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 28, alignment: .leading)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(Color.black)
        .foregroundStyle(Color.black)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.black, lineWidth: 1.25)
        )
        .fixedSize(horizontal: !fullWidth, vertical: true)
        .opacity(isEnabled ? 1.0 : 0.45)
    }
}

/// High-contrast segmented control:
/// - Unselected segments: White background, black text, black outline.
/// - Selected segment: Black background, white text, with a white tick symbol in front of the title.
public struct StelrimSegmentedControl<SelectionValue: Hashable>: View {
    public struct Option: Identifiable, Hashable {
        public let id: SelectionValue
        public let title: String

        public init(id: SelectionValue, title: String) {
            self.id = id
            self.title = title
        }
    }

    @Environment(\.isEnabled) private var isEnabled

    let options: [Option]
    @Binding var selection: SelectionValue

    public init(options: [Option], selection: Binding<SelectionValue>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let active = (option.id == selection)
                Button {
                    selection = option.id
                } label: {
                    HStack(spacing: 4) {
                        if active {
                            Image(systemName: "checkmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        Text(option.title)
                            .font(.callout.weight(active ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(StelrimPalette.controlForeground(isSelected: active))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, minHeight: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(StelrimPalette.controlBackground(isSelected: active))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.black, lineWidth: 1.25)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .opacity(isEnabled ? 1.0 : 0.45)
    }
}

/// Monochrome high-contrast checkbox style:
/// - Light Mode checked: Solid black background with white checkmark tick.
/// - Dark Mode checked: Solid white background with black checkmark tick.
/// - Unchecked: Clean white box with black border (light mode) or dark box with white border (dark mode).
public struct StelrimCheckboxToggleStyle: ToggleStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        let isLight = (colorScheme == .light)
        let boxFill: Color = {
            if configuration.isOn {
                return isLight ? .black : .white
            }
            return isLight ? .white : Color.black.opacity(0.4)
        }()
        let borderColor: Color = isLight ? .black : .white
        let tickColor: Color = isLight ? .white : .black

        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(boxFill)
                        .frame(width: 16, height: 16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(borderColor, lineWidth: 1.4)
                        )
                    if configuration.isOn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(tickColor)
                    }
                }
                configuration.label
                    .foregroundStyle(.primary)
            }
            .frame(minHeight: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "Checked" : "Unchecked")
        .opacity(isEnabled ? 1.0 : 0.45)
    }
}
