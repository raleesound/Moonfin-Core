import 'package:server_core/server_core.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../l10n/app_localizations.dart';

/// The thumb endpoint only takes a width, so a card that reserves its space by
/// height asks for the 16:9 width that fills it.
int landscapeWidthFor(int height) => (height * 16 / 9).round();

/// The parent series artwork, for standing in where an episode still or a
/// chapter frame would give something away. Null when the series offers nothing
/// to show, which leaves the caller on the picture it would have used.
///
/// Often the only picture a special has, since episodes outside a numbered
/// season carry no still of their own while still naming their parent.
String? resolveSeriesLandscapeThumbnailUrl(
  AggregatedItem item,
  ImageApi imageApi, {
  required int maxWidth,
}) {
  final thumbId = item.parentThumbItemId ?? item.seriesId;
  final thumbTag = item.parentThumbImageTag ?? item.seriesThumbImageTag;
  if (thumbId != null &&
      thumbId.isNotEmpty &&
      thumbTag != null &&
      thumbTag.isNotEmpty) {
    return imageApi.getThumbImageUrl(
      thumbId,
      maxWidth: maxWidth,
      tag: thumbTag,
    );
  }

  final seriesId = item.seriesId ?? item.parentPrimaryImageItemId;
  final seriesPrimaryTag =
      item.seriesPrimaryImageTag ?? item.parentPrimaryImageTag;
  if (seriesId != null &&
      seriesId.isNotEmpty &&
      seriesPrimaryTag != null &&
      seriesPrimaryTag.isNotEmpty) {
    return imageApi.getPrimaryImageUrl(
      seriesId,
      maxWidth: maxWidth,
      tag: seriesPrimaryTag,
    );
  }

  return null;
}

/// The show's poster, for an episode on a portrait card. An episode's own
/// picture is a wide still, which a poster card crops to a sliver, so it stands
/// in its show's poster as the home rows do. Null for anything that isn't an
/// episode, or when the show has no poster, which leaves the caller on the
/// picture it would have used.
String? episodeSeriesPosterUrl(
  AggregatedItem item,
  ImageApi imageApi, {
  int? maxHeight,
  int? maxWidth,
}) {
  if (item.type != 'Episode') return null;
  final candidates = [
    (item.seriesId, item.seriesPrimaryImageTag),
    (item.parentPrimaryImageItemId, item.parentPrimaryImageTag),
  ];
  for (final (id, tag) in candidates) {
    if (id != null && id.isNotEmpty && tag != null && tag.isNotEmpty) {
      return imageApi.getPrimaryImageUrl(
        id,
        maxHeight: maxHeight,
        maxWidth: maxWidth,
        tag: tag,
      );
    }
  }
  return null;
}

/// What a poster card under a show's poster says: the show, then the episode's
/// number and name, as the home rows put it. Anything else keeps its own name.
/// The number follows [l10n] when given, else the app's current language.
({String title, String? subtitle}) posterCardCaption(
  AggregatedItem item, [
  AppLocalizations? l10n,
]) {
  final series = item.seriesName?.trim() ?? '';
  if (item.type != 'Episode' || series.isEmpty) {
    return (title: item.name, subtitle: null);
  }
  final code = l10n != null
      ? item.seasonEpisodeLabel(l10n)
      : item.seasonEpisodeCode;
  final name = item.name.trim();
  return (
    title: series,
    subtitle: code == null
        ? name
        : name.isEmpty
        ? code
        : '$code - $name',
  );
}
