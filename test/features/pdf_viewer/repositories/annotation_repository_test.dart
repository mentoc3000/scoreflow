import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:scoreflow/features/pdf_viewer/models/text_annotation.dart';
import 'package:scoreflow/features/pdf_viewer/repositories/annotation_repository.dart';

void main() {
  test('saving a second edit replaces the same annotation file', () async {
    final supportDirectory = await Directory.systemTemp.createTemp('scoreflow');
    addTearDown(() => supportDirectory.delete(recursive: true));
    final pdfPath = path.join(supportDirectory.path, 'Étude – 夜.pdf');
    final repository = AnnotationRepository(supportDirectory: supportDirectory);
    const firstEdit = TextAnnotation(
      id: 'note',
      pageNumber: 1,
      x: 0.1,
      y: 0.2,
      text: 'First edit',
    );
    final secondEdit = firstEdit.copyWith(text: 'Latest edit', x: 0.3, y: 0.4);

    await repository.saveAnnotations(pdfPath, [firstEdit]);
    await repository.saveAnnotations(pdfPath, [secondEdit]);

    final reopened = AnnotationRepository(supportDirectory: supportDirectory);
    expect(await reopened.loadAnnotations(pdfPath), [secondEdit]);

    final annotations = Directory(
      path.join(supportDirectory.path, 'annotations'),
    );
    final files = await annotations.list().toList();
    expect(files, hasLength(1));
    expect(files.single.path, endsWith('.json'));
  });
}
