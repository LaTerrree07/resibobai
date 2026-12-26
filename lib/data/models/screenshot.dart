import 'app_enums.dart';
import 'settings_models.dart';

/// Screenshot row from the `screenshots` table. Dates are UTC.
class Screenshot {
  const Screenshot({
    required this.id,
    required this.imagePath,
    required this.originalFilename,
    required this.categoryId,
    required this.categorySource,
    this.folderId,
    required this.ocrText,
    required this.searchText,
    required this.ocrStatus,
    required this.ocrErrorCode,
    required this.ocrAttempts,
    required this.importedAt,
    required this.updatedAt,
    required this.fileSizeBytes,
    required this.lifecycleStatus,
    required this.searchFilename,
    this.displayName,
    this.searchDisplayName = '',
    this.isFavorite = false,
    this.personalNote = '',
    this.searchNote = '',
    this.categoryLabel,
    this.matchedTagName,
    this.contentSha256,
    this.legacyCategory = '',
    this.searchLegacyCategory = '',
    this.legacyTags = '',
    this.searchLegacyTags = '',
  });

  static const Object _unset = Object();

  final int id;

  /// App-generated relative path inside the private archive (`images/...`).
  final String imagePath;
  final String originalFilename;
  final int categoryId;
  final CategorySource categorySource;

  /// Optional virtual folder. Null means Unfiled.
  final int? folderId;

  /// Original recognized text. Displayed and copied unchanged.
  final String ocrText;

  /// Normalized recognized text used only for search and classification.
  final String searchText;
  final OcrStatus ocrStatus;
  final String? ocrErrorCode;
  final int ocrAttempts;
  final DateTime importedAt;
  final DateTime updatedAt;
  final int fileSizeBytes;
  final LifecycleStatus lifecycleStatus;

  /// Normalized original filename used for filename search.
  final String searchFilename;

  /// Optional user display name. Null means show [originalFilename].
  final String? displayName;

  /// Normalized display name used for search; empty when no custom name.
  final String searchDisplayName;

  /// User favorite flag. Independent of category and OCR status.
  final bool isFavorite;

  /// User-written personal note. Stored separately from recognized text.
  final String personalNote;

  /// Normalized personal note used only for search.
  final String searchNote;

  /// Visible name on cards and Details.
  String get displayTitle {
    final String? name = displayName;
    return (name != null && name.isNotEmpty) ? name : originalFilename;
  }

  /// Resolved category display name from the database, when available. Falls
  /// back to the built-in seed name so custom categories show their real label.
  final String? categoryLabel;

  String get categoryName => categoryLabel ?? Category.nameForId(categoryId);

  /// Tag name that matched the current search query, when the match came from
  /// a tag. Null for library queries and non-tag matches.
  final String? matchedTagName;

  /// SHA-256 hex digest of the archived image bytes. Null for legacy rows that
  /// have not been hashed yet.
  final String? contentSha256;

  /// Former custom category name preserved as legacy metadata after custom
  /// categories were retired. Empty when the screenshot never had one.
  final String legacyCategory;

  /// Normalized former custom category name used only for search.
  final String searchLegacyCategory;

  /// Former custom tag names preserved as legacy metadata after custom tags
  /// were retired, joined with ", ". Empty when the screenshot had no tags.
  final String legacyTags;

  /// Normalized former tag names used only for search.
  final String searchLegacyTags;

  Screenshot copyWith({
    int? id,
    String? imagePath,
    String? originalFilename,
    int? categoryId,
    CategorySource? categorySource,
    Object? folderId = _unset,
    String? ocrText,
    String? searchText,
    OcrStatus? ocrStatus,
    String? ocrErrorCode,
    bool clearOcrErrorCode = false,
    int? ocrAttempts,
    DateTime? importedAt,
    DateTime? updatedAt,
    int? fileSizeBytes,
    LifecycleStatus? lifecycleStatus,
    String? searchFilename,
    Object? displayName = _unset,
    String? searchDisplayName,
    bool? isFavorite,
    String? personalNote,
    String? searchNote,
    String? categoryLabel,
    String? matchedTagName,
    Object? contentSha256 = _unset,
    String? legacyCategory,
    String? searchLegacyCategory,
    String? legacyTags,
    String? searchLegacyTags,
  }) {
    return Screenshot(
      id: id ?? this.id,
      imagePath: imagePath ?? this.imagePath,
      originalFilename: originalFilename ?? this.originalFilename,
      categoryId: categoryId ?? this.categoryId,
      categorySource: categorySource ?? this.categorySource,
      folderId: identical(folderId, _unset)
          ? this.folderId
          : folderId as int?,
      ocrText: ocrText ?? this.ocrText,
      searchText: searchText ?? this.searchText,
      ocrStatus: ocrStatus ?? this.ocrStatus,
      ocrErrorCode: clearOcrErrorCode
          ? null
          : (ocrErrorCode ?? this.ocrErrorCode),
      ocrAttempts: ocrAttempts ?? this.ocrAttempts,
      importedAt: importedAt ?? this.importedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      lifecycleStatus: lifecycleStatus ?? this.lifecycleStatus,
      searchFilename: searchFilename ?? this.searchFilename,
      displayName: identical(displayName, _unset)
          ? this.displayName
          : displayName as String?,
      searchDisplayName: searchDisplayName ?? this.searchDisplayName,
      isFavorite: isFavorite ?? this.isFavorite,
      personalNote: personalNote ?? this.personalNote,
      searchNote: searchNote ?? this.searchNote,
      categoryLabel: categoryLabel ?? this.categoryLabel,
      matchedTagName: matchedTagName ?? this.matchedTagName,
      contentSha256: identical(contentSha256, _unset)
          ? this.contentSha256
          : contentSha256 as String?,
      legacyCategory: legacyCategory ?? this.legacyCategory,
      searchLegacyCategory: searchLegacyCategory ?? this.searchLegacyCategory,
      legacyTags: legacyTags ?? this.legacyTags,
      searchLegacyTags: searchLegacyTags ?? this.searchLegacyTags,
    );
  }
}

/// Real OCR status totals for ready records.
class OcrStatusCounts {
  const OcrStatusCounts({
    this.total = 0,
    this.pending = 0,
    this.processing = 0,
    this.recognized = 0,
    this.noText = 0,
    this.failed = 0,
  });

  final int total;
  final int pending;
  final int processing;
  final int recognized;
  final int noText;
  final int failed;

  int get waiting => pending + processing;
  bool get hasFailed => failed > 0;
  bool get hasPendingWork => waiting > 0;

  static const OcrStatusCounts empty = OcrStatusCounts();
}

class CategoryCount {
  const CategoryCount({required this.categoryId, required this.count});

  final int categoryId;
  final int count;
}
