// An episode on a portrait card shows its show's poster and names the show,
// since its own wide still crops to a sliver there. Wide cards keep the still.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:moonfin/data/models/aggregated_item.dart';
import 'package:moonfin/preference/user_preferences.dart';
import 'package:moonfin/ui/screens/detail/detail_episode_images.dart';
import 'package:moonfin/ui/screens/detail/spotlight/widgets/spotlight_modal_grids.dart';
import 'package:moonfin/ui/widgets/media_card.dart';
import 'package:moonfin/util/platform_detection.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ImageApi extends Mock implements ImageApi {}

AggregatedItem _episode([Map<String, dynamic> extra = const {}]) =>
    AggregatedItem(
      id: 'ep-1',
      serverId: 'srv1',
      rawData: {
        'Id': 'ep-1',
        'Name': 'Ludachristmas',
        'Type': 'Episode',
        'SeriesName': '30 Rock',
        'SeriesId': 'series-1',
        'SeriesPrimaryImageTag': 'series-tag',
        'ParentIndexNumber': 2,
        'IndexNumber': 9,
        'ImageTags': {'Primary': 'still-tag'},
        ...extra,
      },
    );

void main() {
  late _ImageApi imageApi;

  setUp(() {
    imageApi = _ImageApi();
    when(
      () => imageApi.getPrimaryImageUrl(
        any(),
        maxWidth: any(named: 'maxWidth'),
        maxHeight: any(named: 'maxHeight'),
        tag: any(named: 'tag'),
      ),
    ).thenAnswer(
      (i) =>
          'primary:${i.positionalArguments.first}:${i.namedArguments[#tag]}',
    );
  });

  group('episodeSeriesPosterUrl', () {
    test('an episode gets its show poster, not its own still', () {
      expect(
        episodeSeriesPosterUrl(_episode(), imageApi, maxHeight: 360),
        'primary:series-1:series-tag',
      );
    });

    test('falls back to the parent poster when the show has none', () {
      final item = _episode({
        'SeriesPrimaryImageTag': null,
        'ParentPrimaryImageItemId': 'season-1',
        'ParentPrimaryImageTag': 'season-tag',
      });
      expect(
        episodeSeriesPosterUrl(item, imageApi, maxHeight: 360),
        'primary:season-1:season-tag',
      );
    });

    test('null when there is no poster to borrow', () {
      final item = _episode({'SeriesPrimaryImageTag': null});
      expect(episodeSeriesPosterUrl(item, imageApi, maxHeight: 360), isNull);
    });

    test('null for anything that is not an episode', () {
      final movie = AggregatedItem(
        id: 'm1',
        serverId: 'srv1',
        rawData: {
          'Id': 'm1',
          'Name': 'Elf',
          'Type': 'Movie',
          'SeriesId': 'series-1',
          'SeriesPrimaryImageTag': 'series-tag',
        },
      );
      expect(episodeSeriesPosterUrl(movie, imageApi, maxHeight: 360), isNull);
    });
  });

  group('posterCardCaption', () {
    test('names the show, then the episode number and name', () {
      final caption = posterCardCaption(_episode());
      expect(caption.title, '30 Rock');
      expect(caption.subtitle, 'S2:E9 - Ludachristmas');
    });

    test('just the episode name when it has no numbers', () {
      final caption = posterCardCaption(
        _episode({'ParentIndexNumber': null, 'IndexNumber': null}),
      );
      expect(caption.title, '30 Rock');
      expect(caption.subtitle, 'Ludachristmas');
    });

    test('an episode with no name still shows its number', () {
      final caption = posterCardCaption(_episode({'Name': ''}));
      expect(caption.subtitle, 'S2:E9');
    });

    test('an episode with no show name keeps its own name', () {
      final caption = posterCardCaption(_episode({'SeriesName': null}));
      expect(caption.title, 'Ludachristmas');
      expect(caption.subtitle, isNull);
    });
  });

  group('SpotlightMediaGridSection', () {
    late UserPreferences prefs;

    setUp(() async {
      PlatformDetection.setTvMode(false);
      SharedPreferences.setMockInitialValues({});
      final store = PreferenceStore();
      await store.init();
      prefs = UserPreferences(store);
    });

    Future<MediaCard> pumpGrid(
      WidgetTester tester, {
      AggregatedItem? item,
      double aspectRatio = 2 / 3,
      bool landscapeCells = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SpotlightMediaGridSection(
                items: [item ?? _episode()],
                imageApi: imageApi,
                prefs: prefs,
                aspectRatio: aspectRatio,
                landscapeCells: landscapeCells,
                onItemTap: (_) {},
              ),
            ),
          ),
        ),
      );
      return tester.widget<MediaCard>(find.byType(MediaCard));
    }

    testWidgets('a portrait cell shows the show poster and caption', (
      tester,
    ) async {
      final card = await pumpGrid(tester);
      expect(card.imageUrl, 'primary:series-1:series-tag');
      expect(card.title, '30 Rock');
      expect(card.subtitle, 'S2:E9 - Ludachristmas');
    });

    testWidgets('a wide cell keeps the episode still and name', (
      tester,
    ) async {
      final card = await pumpGrid(
        tester,
        aspectRatio: 16 / 9,
        landscapeCells: true,
      );
      expect(card.imageUrl, 'primary:ep-1:still-tag');
      expect(card.title, 'Ludachristmas');
    });

    testWidgets('an episode with no poster to borrow keeps its still', (
      tester,
    ) async {
      final card = await pumpGrid(
        tester,
        item: _episode({'SeriesPrimaryImageTag': null}),
      );
      expect(card.imageUrl, 'primary:ep-1:still-tag');
      expect(card.title, '30 Rock');
    });

    testWidgets('a Seerr title keeps its own art and name', (tester) async {
      final card = await pumpGrid(
        tester,
        item: AggregatedItem(
          id: 'tmdb:123',
          serverId: 'seerr',
          rawData: {
            'Id': 'tmdb:123',
            'Name': 'Elf',
            'Type': 'Movie',
            'PosterPath': '/elf.jpg',
          },
        ),
      );
      expect(card.imageUrl, contains('/elf.jpg'));
      expect(card.title, 'Elf');
      expect(card.subtitle, isNull);
    });
  });
}
