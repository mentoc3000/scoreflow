import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:replay_bloc/replay_bloc.dart';

import '../models/text_annotation.dart';
import '../repositories/annotation_repository.dart';
import 'annotation_event.dart';
import 'annotation_state.dart';

/// Bloc for managing text annotations on PDF pages with undo/redo support
class AnnotationBloc extends ReplayBloc<AnnotationEvent, AnnotationState> {
  final AnnotationRepository _repository;
  Timer? _saveDebounceTimer;
  ({String pdfPath, List<TextAnnotation> annotations})? _pendingSave;
  Future<void> _saveInProgress = Future<void>.value();
  Object? _annotationLoad;
  static const Duration _saveDebounceDuration = Duration(milliseconds: 500);

  AnnotationBloc({required AnnotationRepository repository})
    : _repository = repository,
      super(const AnnotationState()) {
    on<AnnotationsLoadRequested>(_onAnnotationsLoadRequested);
    on<AnnotationAdded>(_onAnnotationAdded);
    on<AnnotationUpdated>(_onAnnotationUpdated);
    on<AnnotationDeleted>(_onAnnotationDeleted);
    on<AnnotationsSaveRequested>(_onAnnotationsSaveRequested);
    on<AnnotationsCleared>(_onAnnotationsCleared);
    on<AnnotationUndoRequested>(_onAnnotationUndoRequested);
    on<AnnotationRedoRequested>(_onAnnotationRedoRequested);
  }

  /// Loads annotations from file
  Future<void> _onAnnotationsLoadRequested(AnnotationsLoadRequested event, Emitter<AnnotationState> emit) async {
    final load = Object();
    _annotationLoad = load;
    final previousWrite = _flushPendingSave();
    emit(AnnotationState(isLoading: true, pdfPath: event.pdfPath));
    clearHistory();

    List<TextAnnotation> annotations = const [];
    try {
      await previousWrite;
      annotations = await _repository.loadAnnotations(event.pdfPath);
    } catch (e) {
      debugPrint('Error loading annotations: $e');
    }

    if (_annotationLoad != load || emit.isDone) return;
    _annotationLoad = null;
    emit(AnnotationState(pdfPath: event.pdfPath, annotations: annotations));
    clearHistory();
  }

  /// Adds a new annotation and saves
  void _onAnnotationAdded(AnnotationAdded event, Emitter<AnnotationState> emit) {
    if (_annotationLoad != null) return;
    final List<TextAnnotation> updatedAnnotations = [...state.annotations, event.annotation];

    emit(state.copyWith(annotations: updatedAnnotations));

    _scheduleSave();
  }

  /// Updates an existing annotation and saves
  void _onAnnotationUpdated(AnnotationUpdated event, Emitter<AnnotationState> emit) {
    if (_annotationLoad != null) return;
    final List<TextAnnotation> updatedAnnotations = state.annotations.map((a) {
      return a.id == event.annotation.id ? event.annotation : a;
    }).toList();

    emit(state.copyWith(annotations: updatedAnnotations));

    _scheduleSave();
  }

  /// Deletes an annotation and saves
  void _onAnnotationDeleted(AnnotationDeleted event, Emitter<AnnotationState> emit) {
    if (_annotationLoad != null) return;
    final List<TextAnnotation> updatedAnnotations = state.annotations.where((a) => a.id != event.annotationId).toList();

    emit(state.copyWith(annotations: updatedAnnotations));

    _scheduleSave();
  }

  /// Schedules a save for the active PDF.
  void _onAnnotationsSaveRequested(AnnotationsSaveRequested event, Emitter<AnnotationState> emit) {
    if (_annotationLoad != null) return;
    _scheduleSave();
  }

  /// Clears all annotations (when closing file)
  void _onAnnotationsCleared(AnnotationsCleared event, Emitter<AnnotationState> emit) {
    _annotationLoad = null;
    unawaited(_flushPendingSave());
    emit(const AnnotationState());
    clearHistory();
  }

  void _scheduleSave() {
    final pdfPath = state.pdfPath;
    if (pdfPath == null) return;

    _pendingSave = (
      pdfPath: pdfPath,
      annotations: List<TextAnnotation>.unmodifiable(state.annotations),
    );
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(_saveDebounceDuration, _flushPendingSave);
  }

  Future<void> _flushPendingSave() {
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = null;
    final save = _pendingSave;
    _pendingSave = null;
    if (save != null) {
      // Wait for the last replacement before writing to the repository again.
      _saveInProgress = _saveInProgress.then((_) async {
        try {
          await _repository.saveAnnotations(save.pdfPath, save.annotations);
        } catch (e) {
          debugPrint('Error saving annotations: $e');
        }
      });
    }
    return _saveInProgress;
  }

  /// Handles undo request
  void _onAnnotationUndoRequested(AnnotationUndoRequested event, Emitter<AnnotationState> emit) {
    if (!canUndo) return;
    undo();
    _scheduleSave();
  }

  /// Handles redo request
  void _onAnnotationRedoRequested(AnnotationRedoRequested event, Emitter<AnnotationState> emit) {
    if (!canRedo) return;
    redo();
    _scheduleSave();
  }

  @override
  Future<void> close() async {
    await super.close();
    await _flushPendingSave();
  }
}
