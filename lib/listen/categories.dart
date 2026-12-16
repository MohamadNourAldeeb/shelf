import 'dart:convert';

import '../data/settings.dart';

/// «استمع» quick-search categories (George, 2026-12-15; design
/// "ListenCategories"): each one is a YouTube search, with sub-filters that
/// add words to it. The searches live here, not in the UI.

/// One sub-filter chip: its label and the words it adds to the search.
class CategoryFilter {
  const CategoryFilter(this.ar, this.en, this.words);
  final String ar;
  final String en;
  final String words;
  String label(bool arabic) => arabic ? ar : en;

  /// The person's own tag: one label in every language.
  factory CategoryFilter.own(String label, String words) => CategoryFilter(
    label.trim(),
    label.trim(),
    words.trim().isEmpty ? label.trim() : words.trim(),
  );

  Map<String, Object?> toJson() => {'label': ar, 'words': words};

  static CategoryFilter? fromJson(Object? e) {
    if (e is! Map) return null;
    final label = e['label'], words = e['words'];
    if (label is! String || words is! String || label.trim().isEmpty) {
      return null;
    }
    return CategoryFilter.own(label, words);
  }
}

class ListenCategory {
  const ListenCategory({
    required this.id,
    required this.ar,
    required this.en,
    required this.subAr,
    required this.subEn,
    required this.icon,
    required this.tint,
    required this.query,
    this.filters = const [],
    this.kinds = const [],
    this.custom = false,
  });

  final String id;
  final String ar;
  final String en;
  final String subAr;
  final String subEn;

  /// A key for the UI's icon table (see listen_categories.dart).
  final String icon;

  /// ARGB colour of the tile.
  final int tint;

  /// What is searched on YouTube.
  final String query;

  /// First row of chips (who/what). "All" is added by the UI.
  final List<CategoryFilter> filters;

  /// Second row of chips (kind), optional.
  final List<CategoryFilter> kinds;
  final bool custom;

  String title(bool arabic) => arabic ? ar : en;

  ListenCategory withFilters(List<CategoryFilter> f) => ListenCategory(
    id: id,
    ar: ar,
    en: en,
    subAr: subAr,
    subEn: subEn,
    icon: icon,
    tint: tint,
    query: query,
    filters: f,
    kinds: kinds,
    custom: custom,
  );
  String sub(bool arabic) => arabic ? subAr : subEn;

  /// The search for the chosen chips (null: none chosen).
  String searchFor({CategoryFilter? filter, CategoryFilter? kind}) => [
    query,
    if (filter != null) filter.words,
    if (kind != null) kind.words,
  ].where((w) => w.trim().isNotEmpty).join(' ');

  Map<String, Object?> toJson() => {'id': id, 'name': ar, 'query': query};

  static ListenCategory? customFromJson(Object? e) {
    if (e is! Map) return null;
    final id = e['id'], name = e['name'], query = e['query'];
    if (id is! String || name is! String || query is! String) return null;
    return ListenCategory.customOf(id: id, name: name, query: query);
  }

  factory ListenCategory.customOf({
    required String id,
    required String name,
    required String query,
  }) => ListenCategory(
    id: id,
    ar: name,
    en: name,
    subAr: query,
    subEn: query,
    icon: 'search',
    tint: 0xFF7CF599,
    query: query,
    custom: true,
  );
}

/// Popular searches shown as chips under the search box.
const popularSearches = [
  'سورة البقرة',
  'أذكار النوم',
  'فيروز صباحًا',
  'قصة يوسف',
  'أم كلثوم',
];

const defaultCategories = <ListenCategory>[
  ListenCategory(
    id: 'quran',
    ar: 'القرآن الكريم',
    en: 'The Holy Quran',
    subAr: 'تلاوات بأصوات كبار القرّاء',
    subEn: 'Recitations by great reciters',
    icon: 'quran',
    tint: 0xFF7CF599,
    query: 'تلاوة القرآن الكريم',
    filters: [
      CategoryFilter(
        'عبد الباسط عبد الصمد',
        'Abdul Basit',
        'عبد الباسط عبد الصمد',
      ),
      CategoryFilter('محمد صديق المنشاوي', 'Al-Minshawi', 'محمد صديق المنشاوي'),
      CategoryFilter('مشاري العفاسي', 'Mishary Alafasy', 'مشاري العفاسي'),
      CategoryFilter('ماهر المعيقلي', 'Maher Al-Muaiqly', 'ماهر المعيقلي'),
      CategoryFilter('ياسر الدوسري', 'Yasser Al-Dosari', 'ياسر الدوسري'),
      CategoryFilter('محمد أيوب', 'Muhammad Ayyub', 'محمد أيوب'),
    ],
    kinds: [
      CategoryFilter('مجوّد', 'Mujawwad', 'مجود'),
      CategoryFilter('مرتّل', 'Murattal', 'مرتل'),
      CategoryFilter('سور كاملة', 'Full surahs', 'سورة كاملة'),
    ],
  ),
  ListenCategory(
    id: 'prophets',
    ar: 'قصص الأنبياء',
    en: 'Stories of the Prophets',
    subAr: 'حلقات مسموعة للصغار والكبار',
    subEn: 'Audio episodes for all ages',
    icon: 'story',
    tint: 0xFFFFC98A,
    query: 'قصص الأنبياء',
    filters: [
      CategoryFilter('قصة يوسف', 'Yusuf', 'قصة يوسف'),
      CategoryFilter('قصة موسى', 'Musa', 'قصة موسى'),
      CategoryFilter('قصة إبراهيم', 'Ibrahim', 'قصة إبراهيم'),
      CategoryFilter('قصة نوح', 'Nuh', 'قصة نوح'),
      CategoryFilter('للأطفال', 'For children', 'للأطفال'),
    ],
  ),
  ListenCategory(
    id: 'adhkar',
    ar: 'أذكار وأدعية',
    en: 'Adhkar & duas',
    subAr: 'أذكار الصباح والمساء والنوم',
    subEn: 'Morning, evening and sleep',
    icon: 'moon',
    tint: 0xFF9DB8FF,
    query: 'أذكار',
    filters: [
      CategoryFilter('الصباح', 'Morning', 'الصباح'),
      CategoryFilter('المساء', 'Evening', 'المساء'),
      CategoryFilter('النوم', 'Sleep', 'النوم'),
      CategoryFilter('أدعية', 'Duas', 'أدعية مستجابة'),
      CategoryFilter('الرقية الشرعية', 'Ruqyah', 'الرقية الشرعية'),
    ],
  ),
  ListenCategory(
    id: 'nasheed',
    ar: 'أناشيد',
    en: 'Nasheeds',
    subAr: 'بلا موسيقى ومع إيقاع',
    subEn: 'With or without rhythm',
    icon: 'mic',
    tint: 0xFFD3B4FF,
    query: 'أناشيد',
    filters: [
      CategoryFilter('بدون موسيقى', 'No music', 'بدون موسيقى'),
      CategoryFilter('بإيقاع', 'With rhythm', 'بالإيقاع'),
      CategoryFilter('للأطفال', 'For children', 'للأطفال'),
    ],
  ),
  ListenCategory(
    id: 'tarab',
    ar: 'الطرب الأصيل',
    en: 'Classic tarab',
    subAr: 'أم كلثوم وفيروز وعبد الحليم',
    subEn: 'Umm Kulthum, Fairuz, Abdel Halim',
    icon: 'music',
    tint: 0xFFFF9F8F,
    query: 'طرب أصيل',
    filters: [
      CategoryFilter('أم كلثوم', 'Umm Kulthum', 'أم كلثوم'),
      CategoryFilter('فيروز', 'Fairuz', 'فيروز'),
      CategoryFilter('عبد الحليم حافظ', 'Abdel Halim', 'عبد الحليم حافظ'),
      CategoryFilter('محمد عبد الوهاب', 'Abdel Wahab', 'محمد عبد الوهاب'),
      CategoryFilter('صباح فخري', 'Sabah Fakhri', 'صباح فخري'),
      CategoryFilter('وديع الصافي', 'Wadih El Safi', 'وديع الصافي'),
    ],
  ),
  ListenCategory(
    id: 'podcast',
    ar: 'بودكاست عربي',
    en: 'Arabic podcasts',
    subAr: 'حوارات وقصص ومعرفة',
    subEn: 'Talks, stories and knowledge',
    icon: 'podcast',
    tint: 0xFF7FE3E0,
    query: 'بودكاست عربي',
    filters: [
      CategoryFilter('حوارات', 'Talks', 'حوار'),
      CategoryFilter('قصص', 'Stories', 'قصص'),
      CategoryFilter('علوم', 'Science', 'علوم'),
      CategoryFilter('تاريخ', 'History', 'تاريخ'),
      CategoryFilter('تطوير الذات', 'Self-growth', 'تطوير الذات'),
    ],
  ),
  ListenCategory(
    id: 'kids',
    ar: 'للأطفال',
    en: 'For children',
    subAr: 'أغانٍ وحكايات مناسبة',
    subEn: 'Songs and tales for kids',
    icon: 'child',
    tint: 0xFFE8B98A,
    query: 'أطفال',
    filters: [
      CategoryFilter('أغاني', 'Songs', 'أغاني أطفال'),
      CategoryFilter('حكايات', 'Tales', 'حكايات قبل النوم'),
      CategoryFilter('تعليم الحروف', 'Letters', 'تعليم الحروف العربية'),
    ],
  ),
  ListenCategory(
    id: 'top',
    ar: 'الأكثر استماعًا',
    en: 'Most played',
    subAr: 'الرائج في الوطن العربي',
    subEn: 'Trending across the Arab world',
    icon: 'fire',
    tint: 0xFF7CF599,
    query: 'أغاني عربية الأكثر استماعا',
    filters: [
      CategoryFilter('خليجي', 'Gulf', 'خليجي'),
      CategoryFilter('مصري', 'Egyptian', 'مصري'),
      CategoryFilter('شامي', 'Levantine', 'شامي'),
      CategoryFilter('عراقي', 'Iraqi', 'عراقي'),
      CategoryFilter('مغربي', 'Maghrebi', 'مغربي'),
    ],
  ),
];

/// What the person chose: shown or not, which ones, in what order, and
/// their own categories. Kept in [Settings].
class CategoryPrefs {
  CategoryPrefs(this.settings);
  final Settings settings;

  static const _on = 'listenCats.on';
  static const _order = 'listenCats.order';
  static const _off = 'listenCats.off';
  static const _custom = 'listenCats.custom';
  static const _deleted = 'listenCats.deleted';
  static const _tags = 'listenCats.tags';

  /// Tags the person edited, by category id (they replace the defaults).
  Map<String, List<CategoryFilter>> get _ownTags {
    try {
      final v = jsonDecode(settings.raw(_tags) ?? '{}') as Map;
      return {
        for (final e in v.entries)
          if (e.key is String && e.value is List)
            e.key as String: [
              for (final t in e.value as List) ?CategoryFilter.fromJson(t),
            ],
      };
    } catch (_) {
      return {};
    }
  }

  /// Whether [id]'s tags were changed from its defaults.
  bool tagsEdited(String id) => _ownTags.containsKey(id);

  /// The tag chips shown inside a category, in order (George: editable,
  /// built-in categories too).
  void setTags(String id, List<CategoryFilter> tags) {
    final all = _ownTags..[id] = tags;
    settings.setRaw(
      _tags,
      jsonEncode({
        for (final e in all.entries)
          e.key: [for (final t in e.value) t.toJson()],
      }),
    );
  }

  /// A built-in category's own tags back.
  void resetTags(String id) {
    final all = _ownTags..remove(id);
    settings.setRaw(
      _tags,
      jsonEncode({
        for (final e in all.entries)
          e.key: [for (final t in e.value) t.toJson()],
      }),
    );
  }

  /// [id] with its current tags, or null when it no longer exists.
  ListenCategory? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  bool get enabled => settings.raw(_on) != '0';
  set enabled(bool v) => settings.setRaw(_on, v ? '1' : '0');

  List<String> _list(String key) {
    try {
      final v = jsonDecode(settings.raw(key) ?? '[]');
      return [
        for (final e in v as List)
          if (e is String) e,
      ];
    } catch (_) {
      return const [];
    }
  }

  List<ListenCategory> get custom {
    try {
      final v = jsonDecode(settings.raw(_custom) ?? '[]') as List;
      return [for (final e in v) ?ListenCategory.customFromJson(e)];
    } catch (_) {
      return const [];
    }
  }

  Set<String> get hidden => _list(_off).toSet();

  /// Every category, in the chosen order (new ones go at the end).
  List<ListenCategory> get all {
    final gone = _list(_deleted).toSet();
    final own = _ownTags;
    final pool = [
      for (final c in [...defaultCategories, ...custom])
        if (!gone.contains(c.id))
          own[c.id] == null ? c : c.withFilters(own[c.id]!),
    ];
    final order = _list(_order);
    int rank(ListenCategory c) {
      final i = order.indexOf(c.id);
      return i < 0 ? order.length + pool.indexOf(c) : i;
    }

    return pool..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  /// The ones shown in «استمع».
  List<ListenCategory> get shown {
    final off = hidden;
    return [
      for (final c in all)
        if (!off.contains(c.id)) c,
    ];
  }

  void setShown(String id, bool on) {
    final off = hidden;
    on ? off.remove(id) : off.add(id);
    settings.setRaw(_off, jsonEncode(off.toList()));
  }

  void setOrder(List<String> ids) => settings.setRaw(_order, jsonEncode(ids));

  /// Adds the person's own category; returns its id.
  String addCustom(String name, String query) {
    final list = custom;
    final id = 'c${DateTime.now().millisecondsSinceEpoch}';
    list.add(
      ListenCategory.customOf(id: id, name: name.trim(), query: query.trim()),
    );
    settings.setRaw(_custom, jsonEncode([for (final c in list) c.toJson()]));
    return id;
  }

  /// Deletes any category: the person's own for good, a built-in one
  /// until «استعادة الافتراضي» (George: built-ins can go too).
  void remove(String id) {
    final list = custom;
    if (list.any((c) => c.id == id)) {
      list.removeWhere((c) => c.id == id);
      settings.setRaw(_custom, jsonEncode([for (final c in list) c.toJson()]));
      resetTags(id);
      return;
    }
    final gone = _list(_deleted).toSet()..add(id);
    settings.setRaw(_deleted, jsonEncode(gone.toList()));
  }

  /// «استعادة الافتراضي»: deleted built-ins back, order and choice back
  /// to the defaults; the person's own categories stay, at the end.
  void resetOrder() {
    settings.setRaw(_order, '[]');
    settings.setRaw(_off, '[]');
    settings.setRaw(_deleted, '[]');
    settings.setRaw(_tags, '{}');
  }
}
