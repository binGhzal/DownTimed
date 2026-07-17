import DownTimedApplication
import DownTimedDomain
import SwiftUI

struct TrackerMediaRow: View {
  let item: MediaSummary

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      TrackerArtwork(
        assetName: item.assetName,
        fallbackSystemImage: item.kind.trackerSystemImage,
        width: 58,
        height: 82
      )

      VStack(alignment: .leading, spacing: 4) {
        Text(item.title)
          .font(.headline)
          .lineLimit(2)
        Text(item.subtitle)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(2)
        if let progressFraction = item.progressFraction {
          ProgressView(value: progressFraction)
            .tint(DownTimedInterfacePalette.lime)
            .accessibilityLabel("Progress")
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
    .accessibilityLabel("\(item.title), \(item.kind.trackerTitle), \(item.subtitle)")
    .accessibilityValue(item.detail)
    .accessibilityIdentifier("dt.row.item.\(item.itemID.accessibilitySuffix)")
  }
}

struct TrackerSessionRow: View {
  let session: TrackingSessionSummary

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      TrackerArtwork(
        assetName: session.media.assetName,
        fallbackSystemImage: session.media.kind.trackerSystemImage,
        width: 68,
        height: 96
      )

      VStack(alignment: .leading, spacing: 5) {
        Text(session.state.trackerTitle.uppercased())
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.black)
          .padding(.horizontal, 10)
          .padding(.vertical, 5)
          .background(DownTimedInterfacePalette.lime, in: Capsule())

        Text(session.media.title)
          .font(.headline)
          .lineLimit(2)
        Text(session.media.subtitle)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(2)
        Text(session.mode.trackerTitle)
          .font(.caption)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)

        if let progressFraction = session.media.progressFraction {
          ProgressView(value: progressFraction)
            .tint(DownTimedInterfacePalette.lime)
            .accessibilityLabel("Progress")
            .accessibilityValue(session.media.detail)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("dt.row.session.\(session.sessionID.accessibilitySuffix)")
  }
}

struct TrackerLogbookRow: View {
  let entry: LogbookEntry

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      TrackerArtwork(
        assetName: entry.assetName,
        fallbackSystemImage: entry.kind.trackerSystemImage,
        width: 52,
        height: 74
      )
      VStack(alignment: .leading, spacing: 4) {
        Text(entry.title)
          .font(.headline)
          .lineLimit(2)
        Text(entry.eventDescription)
          .font(.subheadline)
          .foregroundStyle(DownTimedInterfacePalette.supportingText)
          .lineLimit(2)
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
    switch self {
    case .book: "Book"
    case .audiobook: "Audiobook"
    case .movie: "Movie"
    case .television: "TV Show"
    case .game: "Game"
    case .album: "Album"
    case .podcast: "Podcast"
    }
  }
}

extension TrackingMode {
  var trackerTitle: String {
    switch self {
    case .justEnjoying: "Just Enjoying"
    case .quickLog: "Quick Log"
    case .simpleCounter: "Simple Counter"
    case .keepAJournal: "Keep a Journal"
    case .checkThingsOff: "Check Things Off"
    }
  }
}

extension TrackingSessionState {
  var trackerTitle: String {
    switch self {
    case .planned: "Planned"
    case .active: "Active"
    case .paused: "Paused"
    case .completed: "Completed"
    case .abandoned: "Abandoned"
    case .cancelled: "Cancelled"
    }
  }
}
