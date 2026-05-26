import 'package:flutter_test/flutter_test.dart';
import 'package:link_nest/services/scraper_service.dart';

void main() {
  test('Instagram caption keeps readable text and removes hydration JSON', () {
    const caption =
        'HO Productions - Comedy Shows & Concerts on Instagram: "&#x1f3ad; '
        'Connecticut, your perfect comedy night is here! Get ready to '
        'experience &#x201c;HALWA&#x201d; by Amit Tandon live in Hartford as '
        'part of his North America Tour 2026 &#x1f3a4;&#x2728; With his '
        'trademark clean humor and super relatable stories about marriage, '
        'family, and everyday life, Amit Tandon is all set to give you an '
        'evening filled with laughter and fun &#x1f602;&#x2764;&#xfe0f; '
        '&#x1f4cd; The Theater Of The Performing Arts, Hartford, CT &#x1f4c5; '
        'Sunday, 27 September 2026 &#x1f556; 7:00 PM Bring your friends and '
        'family along for a memorable night of comedy entertainment! '
        '&#x1f39f;&#xfe0f;&#x1f604;" Instagram {"require":[["ScheduledServerJS"';

    const html = '''
      <html>
        <head>
          <meta property="og:title" content="$caption">
          <meta property="og:description" content="$caption">
          <meta property="og:image" content="https://cdn.example.com/post.jpg">
        </head>
        <body>
          <script>{"require":[["ScheduledServerJS","handle"]]}</script>
          <p>$caption</p>
        </body>
      </html>
    ''';

    final result = ScraperService.extractMetadataFromHtml(
      html,
      Uri.parse('https://www.instagram.com/p/example/'),
    );

    expect(result.title.split(' ').length, lessThanOrEqualTo(5));
    expect(result.title, 'HO Productions - Comedy Shows');
    expect(result.description, contains('Connecticut'));
    expect(result.description, contains('“HALWA”'));
    expect(result.description, contains('🎭'));
    expect(result.description, isNot(contains('ScheduledServerJS')));
    expect(result.description, isNot(contains('__bbox')));
    expect(result.content, isNot(contains('{"require"')));
    expect(result.imageUrl, 'https://cdn.example.com/post.jpg');
  });
}
