import ActivityKit
import SwiftUI
import WidgetKit

/// Yarım kalan sayı: kilit ekranında ve Dynamic Island'da kalınan yer ile sıradaki yazı.
/// Dokununca uygulama okumayı kaldığı yerden açar.
struct ReadingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReadingActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .padding(16)
                .activityBackgroundTint(Palette.cream)
                .activitySystemActionForegroundColor(Palette.coffee)
                .widgetURL(WidgetSnapshot.continueReadingURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "cup.and.saucer.fill")
                        .scaledFont(18, relativeTo: .title3)
                        .foregroundStyle(Palette.rose)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(verbatim: context.state.positionText)
                        .scaledFont(15, weight: .semibold, relativeTo: .subheadline)
                        .monospacedDigit()
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(context.state.nextTitle ?? String(localized: "Kaldığın yerden devam et."))
                            .scaledFont(16, design: .serif, relativeTo: .callout)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        ProgressView(value: context.state.fractionRead)
                            .tint(Palette.rose)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "cup.and.saucer.fill")
                    .foregroundStyle(Palette.rose)
            } compactTrailing: {
                Text(verbatim: context.state.positionText)
                    .monospacedDigit()
            } minimal: {
                Image(systemName: "cup.and.saucer.fill")
                    .foregroundStyle(Palette.rose)
            }
            .widgetURL(WidgetSnapshot.continueReadingURL)
        }
    }
}

private struct LockScreenView: View {
    let state: ReadingActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "cup.and.saucer.fill")
                    .scaledFont(14, relativeTo: .footnote)
                    .foregroundStyle(Palette.rose)
                Text((state.nextKicker ?? String(localized: "Sıradaki")).uppercased(with: AppLocale.current))
                    .scaledFont(11, weight: .semibold, relativeTo: .caption2)
                    .tracking(1)
                    .foregroundStyle(Palette.rose)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(verbatim: state.positionText)
                    .scaledFont(13, weight: .semibold, relativeTo: .footnote)
                    .monospacedDigit()
                    .foregroundStyle(Palette.coffeeSecondary)
            }
            Text(state.nextTitle ?? String(localized: "Kaldığın yerden devam et."))
                .scaledFont(18, design: .serif, relativeTo: .headline)
                .foregroundStyle(Palette.coffee)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            ProgressView(value: state.fractionRead)
                .tint(Palette.rose)
        }
        .accessibilityElement(children: .combine)
    }
}
