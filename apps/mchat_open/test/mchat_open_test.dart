import 'package:agentic_web_search/agentic_web_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mchat_open/core/open_storage.dart';
import 'package:mchat_open/main.dart';
import 'package:mchat_open/pages/search_engine_detail_page.dart';
import 'package:mchat_open/pages/search_settings_page.dart';
import 'package:mchat_open/pages/sticker_manage_page.dart';
import 'package:mchat_open/state/open_chat_controller.dart';

void main() {
  testWidgets(
      'Offline Demo Mode: web search trace + sticker modes + single action bar',
      (tester) async {
    final controller = OpenChatController(
      storage: OpenStorage(inMemory: true),
      enableDemoDelays: false,
    );
    await tester.pumpWidget(MChatOpenApp(controller: controller));
    await tester.pumpAndSettle();

    // 1. 未配置 API 时出现离线演示模式入口，且 UI 中无违规品牌词
    expect(find.text('进入离线演示模式'), findsOneWidget);
    expect(find.textContaining('Chat' 'GPT'), findsNothing);

    await tester.tap(find.text('进入离线演示模式'));
    await tester.pumpAndSettle();

    // 2. 演示双源联网搜索并展开溯源胶囊
    await tester.tap(find.text('演示：双源联网溯源'));
    await tester.pumpAndSettle();

    expect(find.textContaining('已参考 2 条联网溯源'), findsOneWidget);
    await tester.tap(find.textContaining('已参考 2 条联网溯源'));
    await tester.pumpAndSettle();
    expect(find.textContaining('知乎直答（演示）'), findsOneWidget);
    expect(find.textContaining('Keenable（演示）'), findsOneWidget);

    // 3. 运行 text_and_sticker 演示并验证单排操作栏
    await controller.runDemoScenario('text_and_sticker');
    await tester.pumpAndSettle();

    final aiMessages = controller.activeConversation.messages
        .where((m) => m.role.name == 'assistant')
        .toList();
    expect(aiMessages.length, 2);
    // 滚到底部验证最新一条混合消息仅渲染唯一单排操作栏
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('action_bar_${aiMessages.last.id}')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(ValueKey('action_bar_${aiMessages.last.id}')),
        matching: find.byIcon(Icons.copy_rounded),
      ),
      findsOneWidget,
    );

    // 4. 运行 sticker_only 演示并验证选图诊断在 StickerManagePage 实时可见
    await controller.runDemoScenario('sticker_only');
    await tester.pumpAndSettle();

    expect(controller.stickerPlanner.lastDiagnostic, isNotNull);
    expect(controller.stickerPlanner.lastDiagnostic!.matchedLabel, '加油');

    await tester.pumpWidget(
      MaterialApp(home: StickerManagePage(controller: controller)),
    );
    await tester.pumpAndSettle();
    expect(find.text('最近一次选图诊断'), findsOneWidget);
    expect(find.textContaining('命中「加油」'), findsOneWidget);
  });

  testWidgets(
      'Two-level search settings: 0 TextFields on L1, obscureText toggle & dual sync on L2',
      (tester) async {
    final controller = OpenChatController(
      storage: OpenStorage(inMemory: true),
      enableDemoDelays: false,
    );
    await controller.initialize();

    await tester.pumpWidget(
      MaterialApp(home: SearchSettingsPage(controller: controller)),
    );
    await tester.pumpAndSettle();

    // 一级页零输入框
    expect(find.byType(TextField), findsNothing);
    expect(find.text('智能双源（推荐）'), findsOneWidget);

    // 点击进入二级页
    await tester.tap(find.text('智能双源（推荐）'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchEngineDetailPage), findsOneWidget);
    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields.length, 2);
    expect(fields[0].obscureText, isTrue);
    expect(fields[1].obscureText, isTrue);

    // 切换第一个框的明文显示
    await tester.tap(find.byIcon(Icons.visibility_outlined).first);
    await tester.pumpAndSettle();
    final updatedFields =
        tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(updatedFields[0].obscureText, isFalse);

    // 输入凭据并验证同步到独立引擎状态
    await tester.enterText(find.byType(TextField).at(0), 'demo-zhihu-token');
    await tester.enterText(find.byType(TextField).at(1), 'demo-keen-token');
    await tester.pumpAndSettle();

    expect(
      controller.config.searchConfig.keyOf(SearchEngines.zhihu),
      'demo-zhihu-token',
    );
    expect(
      controller.config.searchConfig.keyOf(SearchEngines.keenable),
      'demo-keen-token',
    );
    expect(controller.config.searchConfig.hasZhihuKey, isTrue);
  });
}
