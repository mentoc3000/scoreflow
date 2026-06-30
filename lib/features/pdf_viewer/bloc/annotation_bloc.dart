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
  Completer<void>? _saveCompleter;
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
    emit(state.copyWith(isLoading: true, pdfPath: event.pdfPath));

    try {
      final List<TextAnnotation> annotations = await _repository.loadAnnotations(event.pdfPath);
      emit(state.copyWith(annotations: annotations, isLoading: false));
    } catch (e) {
      debugPrint('Error loading annotations: $e');
      emit(state.copyWith(isLoading: false));
    }
  }

  /// Adds a new annotation and saves
  Future<void> _onAnnotationAdded(AnnotationAdded event, Emitter<AnnotationState> emit) async {
    final List<TextAnnotation> updatedAnnotations = [...state.annotations, event.annotation];

    emit(state.copyWith(annotations: updatedAnnotations));

    await _saveAnnotations(emit);
  }

  /// Updates an existing annotation and saves
  Future<void> _onAnnotationUpdated(AnnotationUpdated event, Emitter<AnnotationState> emit) async {
    final List<TextAnnotation> updatedAnnotations = state.annotations.map((a) {
      return a.id == event.annotation.id ? event.annotation : a;
    }).toList();

    emit(state.copyWith(annotations: updatedAnnotations));

    await _saveAnnotations(emit);
  }

  /// Deletes an annotation and saves
  Future<void> _onAnnotationDeleted(AnnotationDeleted event, Emitter<AnnotationState> emit) async {
    final List<TextAnnotation> updatedAnnotations = state.annotations.where((a) => a.id != event.annotationId).toList();

    emit(state.copyWith(annotations: updatedAnnotations));

    await _saveAnnotations(emit);
  }

  /// Saves annotations to file
  Future<void> _onAnnotationsSaveRequested(AnnotationsSaveRequested event, Emitter<AnnotationState> emit) async {
    await _saveAnnotations(emit);
  }

  /// Clears all annotations (when closing file)
  void _onAnnotationsCleared(AnnotationsCleared event, Emitter<AnnotationState> emit) {
    emit(const AnnotationState());
  }

  /// Helper to save annotations to file with debouncing
  Future<void> _saveAnnotations(Emitter<AnnotationState> emit) async {
    if (state.pdfPath == null) return;

    // Cancel any pending save and complete its future
    _saveDebounceTimer?.cancel();
    if (_saveCompleter != null && !_saveCompleter!.isCompleted) {
      _saveCompleter!.complete();
    }

    // Create a new completer for this save operation
    _saveCompleter = Completer<void>();

    emit(state.copyWith(isSaving: true));

    // Set up a new debounced save
    _saveDebounceTimer = Timer(_saveDebounceDuration, () async {
      if (state.pdfPath == null) {
        if (_saveCompleter != null && !_saveCompleter!.isCompleted) {
          _saveCompleter!.complete();
        }
        return;
      }

      try {
        await _repository.saveAnnotations(state.pdfPath!, state.annotations);
      } catch (e) {
        debugPrint('Error saving annotations: $e');
      }

      if (_saveCompleter != null && !_saveCompleter!.isCompleted) {
        _saveCompleter!.complete();
      }
    });

    // Wait for the save to complete before proceeding
    await _saveCompleter!.future;

    // Only emit if the bloc is still open
    if (!isClosed && !emit.isDone) {
      emit(state.copyWith(isSaving: false));
    }
  }

  /// Handles undo request
  void _onAnnotationUndoRequested(AnnotationUndoRequested event, Emitter<AnnotationState> emit) {
    undo();
  }

  /// Handles redo request
  void _onAnnotationRedoRequested(AnnotationRedoRequested event, Emitter<AnnotationState> emit) {
    redo();
  }

  @override
  Future<void> close() {
    _saveDebounceTimer?.cancel();
    if (_saveCompleter != null && !_saveCompleter!.isCompleted) {
      _saveCompleter!.complete();
    }
    return super.close();
  }
}
