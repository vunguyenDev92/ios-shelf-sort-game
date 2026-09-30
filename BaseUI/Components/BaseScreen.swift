import SwiftUI

public struct BaseScreen<Content: View>: View {
    private let title: LocalizedStringKey?
    private let background: Color
    private let content: Content

    public init(
        title: LocalizedStringKey? = nil,
        background: Color = BaseColor.background,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.background = background
        self.content = content()
    }

    public var body: some View {
        ZStack {
            background.ignoresSafeArea()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationTitle(title ?? "")
    }
}

public struct BaseScrollScreen<Content: View>: View {
    private let title: LocalizedStringKey?
    private let showsIndicators: Bool
    private let content: Content

    public init(
        title: LocalizedStringKey? = nil,
        showsIndicators: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.showsIndicators = showsIndicators
        self.content = content()
    }

    public var body: some View {
        BaseScreen(title: title, background: BaseColor.groupedBackground) {
            ScrollView(.vertical, showsIndicators: showsIndicators) {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(BaseSpacing.medium)
            }
        }
    }
}

public struct BaseSection<Content: View>: View {
    private let title: LocalizedStringKey?
    private let footer: LocalizedStringKey?
    private let content: Content

    public init(
        _ title: LocalizedStringKey? = nil,
        footer: LocalizedStringKey? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BaseSpacing.small) {
            if let title {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(BaseColor.primaryText)
                    .accessibilityAddTraits(.isHeader)
            }

            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .baseCardStyle()

            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(BaseColor.secondaryText)
                    .padding(.horizontal, BaseSpacing.small)
            }
        }
    }
}

#Preview {
    NavigationStack {
        BaseScrollScreen(title: "Account") {
            VStack(spacing: BaseSpacing.large) {
                BaseSection("Profile", footer: "Your details are visible only to you.") {
                    VStack(alignment: .leading, spacing: BaseSpacing.small) {
                        Text("Taylor")
                            .font(.title3.weight(.semibold))
                        Text("taylor@example.com")
                            .foregroundStyle(.secondary)
                    }
                }
                BaseSection("Preferences") {
                    Toggle("Notifications", isOn: .constant(true))
                }
            }
        }
    }
}
