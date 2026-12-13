import 'dart:math';

import 'models.dart';

/// Список, который подгружается по страницам (лента и комментарии).
///
/// Страницы на бэкенде считаются по смещению, поэтому при появлении новых
/// записей возможны повторы: они отсеиваются по id.
class PagedList<T> {
  PagedList({
    required this.fetch,
    required this.idOf,
    required this.onChanged,
    this.pageSize = 10,
  });

  final Future<PageData<T>> Function(int page, int size) fetch;
  final int Function(T item) idOf;
  final void Function() onChanged;
  final int pageSize;

  final List<T> items = [];
  int total = 0;
  bool loading = false;
  bool loadedOnce = false;
  Object? error;

  int _nextPage = 1;
  int _pages = 1;

  /// Растёт при каждом обновлении, чтобы отбросить опоздавшие ответы.
  int _generation = 0;

  bool get hasMore => _nextPage <= _pages;

  Future<void> refresh() async {
    final generation = ++_generation;
    loading = true;
    error = null;
    onChanged();
    try {
      final data = await fetch(1, pageSize);
      if (generation != _generation) return;
      items
        ..clear()
        ..addAll(data.items);
      total = data.total;
      _pages = data.pages;
      _nextPage = 2;
      loadedOnce = true;
    } catch (e) {
      if (generation != _generation) return;
      error = e;
    }
    loading = false;
    onChanged();
  }

  Future<void> loadMore() async {
    if (loading || !loadedOnce || !hasMore) return;
    final generation = _generation;
    loading = true;
    error = null;
    onChanged();
    try {
      var added = 0;
      while (added == 0 && hasMore) {
        final data = await fetch(_nextPage, pageSize);
        if (generation != _generation) return;
        final known = items.map(idOf).toSet();
        final fresh = data.items
            .where((e) => !known.contains(idOf(e)))
            .toList();
        items.addAll(fresh);
        added = fresh.length;
        total = data.total;
        _pages = data.pages;
        _nextPage++;
      }
    } catch (e) {
      if (generation != _generation) return;
      error = e;
    }
    loading = false;
    onChanged();
  }

  /// Новая запись в конце списка (комментарии идут от старых к новым).
  void append(T item) {
    final wasComplete = !hasMore;
    total++;
    _pages = (total / pageSize).ceil();
    if (wasComplete) {
      items.add(item);
      _nextPage = _pages + 1;
    }
    onChanged();
  }

  void replace(T item) {
    final index = items.indexWhere((e) => idOf(e) == idOf(item));
    if (index == -1) return;
    items[index] = item;
    onChanged();
  }

  void remove(int id) {
    final before = items.length;
    items.removeWhere((e) => idOf(e) == id);
    if (items.length == before) return;
    total = max(0, total - 1);
    _pages = (total / pageSize).ceil();
    // Записи сместились: следующая страница считается заново.
    _nextPage = items.length >= total
        ? _pages + 1
        : items.length ~/ pageSize + 1;
    onChanged();
  }
}
