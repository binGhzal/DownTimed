import DownTimedApplication
import DownTimedDomain
import Foundation
import SwiftUI

struct TrackerSessionRowPresentation: Equatable {
  let stateBadgeTitle: String?
  let accessibilityValue: String

  init(
    session: TrackingSessionSummary,
    locale: Locale = .current
  ) {
    let stateTitle = session.state.trackerTitle(locale: locale)
    switch session.state {
    case .active:
      stateBadgeTitle = nil
    case .planned, .paused, .completed, .abandoned, .cancelled:
      stateBadgeTitle = stateTitle.uppercased(with: locale)
    }
    accessibilityValue = DownTimedLocalization.localized(
      .trackerRowSessionAccessibilityValue(stateTitle, session.media.detail),
      locale: locale
    )
  }
}

struct TrackerMediaRow: View {
  let item: MediaSummary

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    DownTimedAdaptiveStack(
      horizontalAlignment: .top,
      horizontalSpacing: 12,
      verticalSpacing: 12
    ) {
      TrackerArtwork(
        assetName: item.assetName,
        fallbackSystemImage: item.kind.trackerSystemImage,
        width: 58,
        height: 82
      )

      VStack(alignment: .leading, spacing: 4) {
        Text(item.title)
          .font(.headline)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        Text(item.subtitle)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        if let progressFraction = item.progressFraction {
          ProgressView(value: progressFraction)
            .tint(DownTimedInterfacePalette.lime)
            .accessibilityLabel(
              DownTimedLocalization.localized(.trackerAccessibilityProgress)
            )
            .accessibilityValue(item.detail)
        } else {
          Text(item.detail)
            .font(.caption)
            .foregroundStyle(DownTimedInterfacePalette.supportingText)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(
      DownTimedLocalization.localized(
        .trackerRowItemAccessibilityLabel(item.title, item.kind.trackerTitle, item.subtitle))
    )
    .accessibilityValue(item.detail)
    .accessibilityIdentifier("dt.row.item.\(item.itemID.accessibilitySuffix)")
  }
}

struct TrackerSessionRow: View {
  let session: TrackingSessionSummary

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.locale) private var locale

  var body: some View {
    let presentation = TrackerSessionRowPresentation(
      session: session,
      locale: locale
    )

    DownTimedAdaptiveStack(
      horizontalAlignment: .top,
      horizontalSpacing: 12,
      verticalSpacing: 12
    ) {
      TrackerArtwork(
        assetName: session.media.assetName,
        fallbackSystemImage: session.media.kind.trackerSystemImage,
        width: 68,
        height: 96
      )

      VStack(alignment: .leading, spacing: 5) {
        if let stateBadgeTitle = presentation.stateBadgeTitle {
          Text(stateBadgeTitle)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(DownTimedInterfacePalette.lime, in: Capsule())
            .accessibilityHidden(true)
        }

        Text(session.media.title)
          .font(.headline)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        Text(session.media.subtitle)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        Text(session.mode.trackerTitle)
          .font(.caption)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)

        if let progressFraction = session.media.progressFraction {
          ProgressView(value: progressFraction)
            .tint(DownTimedInterfacePalette.lime)
            .accessibilityLabel(
              DownTimedLocalization.localized(.trackerAccessibilityProgress)
            )
            .accessibilityValue(session.media.detail)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityValue(presentation.accessibilityValue)
    .accessibilityIdentifier("dt.row.session.\(session.sessionID.accessibilitySuffix)")
  }
}

struct TrackerLogbookRow: View {
  let entry: LogbookEntry

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    DownTimedAdaptiveStack(
      horizontalAlignment: .top,
      horizontalSpacing: 12,
      verticalSpacing: 12
    ) {
      TrackerArtwork(
        assetName: entry.assetName,
        fallbackSystemImage: entry.kind.trackerSystemImage,
        width: 52,
        height: 74
      )
      VStack(alignment: .leading, spacing: 4) {
        Text(entry.title)
          .font(.headline)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        Text(entry.eventDescription)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(DownTimedDynamicTypeLayout.lineLimit(2, at: dynamicTypeSize))
        TrackerLogOccurrenceText(occurrence: entry.occurrence, detailed: false)
          .font(.caption)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("dt.row.log-event.\(entry.id.accessibilitySuffix)")
  }
}

struct TrackerArtwork: View {
  let assetName: String
  let fallbackSystemImage: String
  let width: CGFloat
  let height: CGFloat

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .fill(.quaternary)
      Image(systemName: fallbackSystemImage)
        .font(.title3)
        .foregroundStyle(.secondary)
      Image(assetName)
        .resizable()
        .scaledToFill()
    }
    .frame(width: width, height: height)
    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    .accessibilityHidden(true)
  }
}

extension ContentKind {
  var trackerSystemImage: String {
    switch self {
    case .book: "book.closed"
    case .audiobook: "headphones"
    case .movie: "film"
    case .television: "tv"
    case .game: "gamecontroller"
    case .album: "music.note.list"
    case .podcast: "mic"
    }
  }

  var trackerTitle: String {
    trackerTitle(locale: .current)
  }

  func trackerTitle(locale: Locale) -> String {
    switch self {
    case .book:
      DownTimedLocalization.localized(.contentKindBook, locale: locale)
    case .audiobook:
      DownTimedLocalization.localized(.contentKindAudiobook, locale: locale)
    case .movie:
      DownTimedLocalization.localized(.contentKindMovie, locale: locale)
    case .television:
      DownTimedLocalization.localized(.contentKindTelevision, locale: locale)
    case .game:
      DownTimedLocalization.localized(.contentKindGame, locale: locale)
    case .album:
      DownTimedLocalization.localized(.contentKindAlbum, locale: locale)
    case .podcast:
      DownTimedLocalization.localized(.contentKindPodcast, locale: locale)
    }
  }
}

extension TrackingMode {
  var trackerTitle: String {
    switch self {
    case .justEnjoying:
      DownTimedLocalization.localized(.trackingModeJustEnjoying)
    case .quickLog:
      DownTimedLocalization.localized(.trackingModeQuickLog)
    case .simpleCounter:
      DownTimedLocalization.localized(.trackingModeSimpleCounter)
    case .keepAJournal:
      DownTimedLocalization.localized(.trackingModeKeepAJournal)
    case .checkThingsOff:
      DownTimedLocalization.localized(.trackingModeCheckThingsOff)
    }
  }
}

extension TrackingSessionState {
  var trackerTitle: String {
    trackerTitle(locale: .current)
  }

  func trackerTitle(locale: Locale) -> String {
    switch self {
    case .planned:
      DownTimedLocalization.localized(.trackingStatePlanned, locale: locale)
    case .active:
      DownTimedLocalization.localized(.trackingStateActive, locale: locale)
    case .paused:
      DownTimedLocalization.localized(.trackingStatePaused, locale: locale)
    case .completed:
      DownTimedLocalization.localized(.trackingStateCompleted, locale: locale)
    case .abandoned:
      DownTimedLocalization.localized(.trackingStateAbandoned, locale: locale)
    case .cancelled:
      DownTimedLocalization.localized(.trackingStateCancelled, locale: locale)
    }
  }

  func trackerBadgeTitle(locale: Locale = .current) -> String {
    trackerTitle(locale: locale).uppercased(with: locale)
  }
}
