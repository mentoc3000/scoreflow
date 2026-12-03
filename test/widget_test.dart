import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/annotation_repository.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/recent_files_repository.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/tab_persistence_repository.dart';
import 'package:scoreflow/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final platform in [TargetPlatform.windows, TargetPlatform.macOS]) {
    testWidgets(
      'ScoreFlow opens on ${platform.name}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await tester.pumpWidget(
          ScoreFlowApp(
            recentFilesRepository: RecentFilesRepository(prefs),
            tabPersistenceRepository: TabPersistenceRepository(prefs),
            annotationRepository: AnnotationRepository(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Open PDF'), findsOneWidget);
        expect(
          find.byType(PlatformMenuBar),
          platform == TargetPlatform.macOS ? findsOneWidget : findsNothing,
        );
      },
      variant: TargetPlatformVariant({platform}),
    );
  }
}
