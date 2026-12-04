import 'dart:convert';

import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart' as http_testing;
import 'package:test/test.dart';

void main() {
  group('ZhihuSearchEngine & UTF-8 decoding', () {
    test('explicit UTF-8 decoding without charset header & PascalCase Data.Items', () async {
      const String realBody = '''
{
  "Code": 0,
  "Message": "success",
  "Data": {
    "HasMore": false,
    "Items": [
      {
        "Title": "开源智能体检索架构实践",
        "ContentText": "端侧三步流水线支持并发融合与正文直读。",
        "Url": "https://example.com/article/1",
        "AuthorName": "技术专栏"
      }
    ]
  }
}
''';
      final SearchService svc = SearchService(
        clientFactory: () => http_testing.MockClient((http.Request req) async {
          expect(req.url.host, 'developer.zhihu.com');
          expect(req.url.queryParameters['Query'], 'AI');
          expect(req.url.queryParameters['Count'], '6');
          expect(req.headers['Content-Type'], 'application/json');
          return http.Response.bytes(
            utf8.encode(realBody),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }),
      );

      final SearchOutcome outcome = await svc.search(
        config: SearchConfig(
          activeEngine: SearchEngines.zhihu,
          apiKeys: <String, String>{SearchEngines.zhihu: 'demo-secret'},
        ),
        queries: <String>['AI'],
      );
      expect(outcome.error, isNull);
      expect(outcome.results.length, 1);
      expect(outcome.results.first.title, '开源智能体检索架构实践');
      expect(outcome.results.first.url, 'https://example.com/article/1');
    });

    test('surfaces non-zero business Code error on HTTP 200', () async {
      const String errBody =
          '{"Code": 20001, "Message": "Authorization failed", "Data": null}';
      final SearchService svc = SearchService(
        clientFactory: () => http_testing.MockClient(
          (_) async => http.Response.bytes(utf8.encode(errBody), 200),
        ),
      );
      final SearchOutcome outcome = await svc.search(
        config: SearchConfig(
          activeEngine: SearchEngines.zhihu,
          apiKeys: <String, String>{SearchEngines.zhihu: 'bad-secret'},
        ),
        queries: <String>['AI'],
      );
      expect(outcome.hasResults, isFalse);
      expect(outcome.error, contains('20001'));
      expect(outcome.error, contains('Authorization failed'));
    });

    test('migrates legacy openapi.zhihu.com & deduplicates Bearer prefix', () {
      final SearchConfig cfg = SearchConfig.fromJson(<String, dynamic>{
        'activeEngine': 'zhihu',
        'zhihuBaseUrl': 'https://openapi.zhihu.com/',
        'apiKeys': <String, String>{'zhihu': 'Bearer raw-secret'},
      });
      expect(cfg.effectiveZhihuBaseUrl, 'https://developer.zhihu.com');
      final SearchRequest req = const ZhihuSearchEngine().buildRequest(
        config: cfg,
        query: 'test',
        maxResults: 3,
      );
      expect(req.headers['Authorization'], 'Bearer raw-secret');
    });
  });

  group('Keenable & Dual-Source Agentic Pipeline', () {
    test('KeenableFetchClient uses /v1/fetch/public without key', () async {
      String? hitUrl;
      final http.Client client = http_testing.MockClient((http.Request req) async {
        hitUrl = req.url.toString();
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{'title': 'Doc', 'markdown': 'Body'}),
          ),
          200,
        );
      });
      final WebPageRead? page = await KeenableFetchClient.fetch(
        'https://example.com/doc',
        client: client,
      );
      expect(hitUrl, SearchEngines.keenablePublicFetchEndpoint);
      expect(page?.content, 'Body');
    });

    test('AgenticWebResearch executes 3-step plan + search + deep read', () async {
      final SearchService svc = SearchService(
        clientFactory: () => http_testing.MockClient((http.Request req) async {
          if (req.url.path.contains('fetch')) {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, dynamic>{
                  'title': 'Full Doc',
                  'markdown': 'Detailed architecture notes',
                }),
              ),
              200,
            );
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'results': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'title': 'Result 1',
                    'url': 'https://example.com/1',
                    'snippet': 'Snippet 1',
                  },
                ],
              }),
            ),
            200,
          );
        }),
      );

      final AgenticWebResearch research = AgenticWebResearch(search: svc);
      final WebResearchResult res = await research.run(
        searchConfig: SearchConfig(activeEngine: SearchEngines.smartDual),
        userText: 'Explain Flutter architecture',
        recentContextLines: const <String>[],
        manualSearch: true,
        llmCompleter: (_, _) async =>
            '{"need_search":true,"queries":["Flutter architecture"],"route":"keenable","need_deep_read":true}',
      );

      expect(res.sources.length, 1);
      expect(res.pages.length, 1);
      expect(res.pages.first.content, 'Detailed architecture notes');
      expect(res.buildContextBlock(), contains('Detailed architecture notes'));
    });
  });
}
