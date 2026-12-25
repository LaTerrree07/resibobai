/// Approved English copy from BRAND_GUIDELINES.md §6 and
/// UI_UX_SPECIFICATION.md §7. The brand name and tagline are the only
/// non-English strings.
abstract final class AppStrings {
  static const String appName = 'ResiboBai';
  static const String tagline = 'Naay resibo, walay lusot.';

  // Home.
  static const String homeHeadline = 'Find what matters.';
  static const String homeSubtitle = 'Your screenshots, organized and searchable.';
  static const String importScreenshots = 'Import screenshots';
  static const String recentSection = 'Recently added';
  static const String viewAll = 'View all';

  // Search.
  static const String searchTitle = 'Search';
  static const String searchHint = 'Search your screenshots';
  static const String searchEmpty = 'Search for words inside your screenshots.';
  static const String searchExampleHint =
      'Try a word like "receipt" or "meeting".';
  static const String noResultsHeadline = 'No matching screenshots found.';
  static const String noResultsHint = 'Try another keyword or clear your filters.';
  static const String searchPendingNote =
      'Some screenshots are still waiting for text recognition and are not searchable yet.';

  // Library.
  static const String libraryTitle = 'Library';
  static const String emptyLibrary = 'Your library is empty.';
  static const String emptyLibraryHint = 'Import screenshots to get started.';
  static const String emptyCategory = 'No screenshots in this category.';
  static const String allCategories = 'All';
  static const String allCategoriesTitle = 'Categories';
  static const String viewAllCategories = 'View all categories';
  static const String favorites = 'Favorites';
  static const String addToFavorites = 'Add to favorites';
  static const String removeFromFavorites = 'Remove from favorites';
  static const String addedToFavorites = 'Added to favorites.';
  static const String removedFromFavorites = 'Removed from favorites.';
  static const String favoriteUpdateFailed =
      'Could not update favorites. Try again.';
  static const String emptyFavorites = 'No favorite screenshots yet.';
  static const String emptyFavoritesHint =
      'Open a screenshot and tap the star to add it here.';
  static const String favoriteIndicator = 'Favorite';
  static const String personalNote = 'Personal note';
  static const String noPersonalNote = 'No personal note.';
  static const String addNote = 'Add note';
  static const String editNote = 'Edit note';
  static const String saveNote = 'Save note';
  static const String noteSaved = 'Note saved.';
  static const String noteRemoved = 'Note removed.';
  static const String noteSaveFailed =
      'Could not save the note. Try again.';
  static const String removeNote = 'Remove note';
  static const String removeNoteTitle = 'Remove this personal note?';
  static const String removeNoteMessage =
      'Only your personal note is removed. The screenshot, recognized text '
      'and category stay unchanged.';
  static const String noteMatch = 'Personal note';
  static const String manageCategories = 'Manage categories';
  static const String newCategory = 'New category';
  static const String categoryNameLabel = 'Category name';
  static const String create = 'Create';
  static const String rename = 'Rename';
  static const String renameCategory = 'Rename category';
  static const String deleteCategory = 'Delete category';
  static const String categoryNameDuplicate =
      'A category with this name already exists.';
  static const String categorySaved = 'Category saved.';
  static const String categoryCreated = 'Category created.';
  static const String categorySaveFailed =
      'Could not save the category. Try again.';
  static const String categoryDeleted = 'Category deleted.';
  static const String categoryDeleteFailed =
      'Could not delete this category. Try again.';
  static const String builtIn = 'Built-in';
  static const String custom = 'Custom';
  static const String deleteCategoryTitle = 'Delete this category?';
  static const String deleteCategoryHint =
      'Its screenshots move to Others. Screenshots, notes, tags and favorites '
      'are kept.';

  static String deleteCategoryMessage(int count) => count == 1
      ? '1 screenshot will move to Others. The screenshot, note, tags and '
            'favorite state are kept.'
      : '$count screenshots will move to Others. The screenshots, notes, tags '
            'and favorite states are kept.';

  static const String unnamedCategoryError = 'Category name is invalid.';
  static const String tags = 'Tags';
  static const String tag = 'Tag';
  static const String tagMatch = 'Tag';
  static const String filterByTag = 'Filter by tag';
  static const String allTags = 'All tags';
  static const String noTagsYet = 'No tags yet.';
  static const String addTags = 'Add tags';
  static const String newTag = 'New tag';
  static const String tagNameLabel = 'Tag name';
  static const String tagSaved = 'Tag saved.';
  static const String tagCreated = 'Tag created.';
  static const String tagDeleted = 'Tag deleted.';
  static const String tagSaveFailed = 'Could not save the tag. Try again.';
  static const String tagDeleteFailed = 'Could not delete this tag. Try again.';
  static const String tagUpdateFailed = 'Could not update tags. Try again.';
  static const String tagDuplicate = 'A tag with this name already exists.';
  static const String tagLimitReached =
      'This screenshot already has 20 tags. Remove one to add another.';
  static const String manageTags = 'Manage tags';
  static const String renameTag = 'Rename tag';
  static const String deleteTagTitle = 'Delete this tag?';
  static const String searchTagsHint = 'Search tags';
  static const String close = 'Close';
  static const String selectScreenshots = 'Select';
  static const String selectAllLoaded = 'Select all loaded';
  static const String clearSelection = 'Clear selection';
  static const String exitSelection = 'Exit selection mode';
  static const String selectionCleared = 'Selection cleared.';
  static const String selectionLimit =
      'You can select up to 50 screenshots at once.';
  static const String shareLimit =
      'You can share up to 10 screenshots at once.';
  static const String batchShareMissing =
      'Some selected images are unavailable. Nothing was shared.';
  static const String batchShareFailed = 'Could not open the share sheet.';
  static const String deleteSelectedTitle = 'Delete selected screenshots?';
  static const String batchCategoryUpdated = 'Category updated.';
  static const String batchFavoriteUpdated = 'Favorites updated.';
  static const String batchFailed = 'Some screenshots could not be updated.';
  static const String batchDeleteDone = 'Deletion finished.';
  static const String batchNoFilesShared = 'Nothing was shared.';
  static const String duplicatesSkipped = 'Duplicates skipped';
  static const String recentSearches = 'Recent searches';
  static const String dateFilter = 'Date';
  static const String dateFilterAllTime = 'All time';
  static const String dateFilterToday = 'Today';
  static const String dateFilterLast7Days = 'Last 7 days';
  static const String dateFilterThisMonth = 'This month';
  static const String dateFilterCustom = 'Custom range…';
  static const String clearFilters = 'Clear filters';
  static const String dateRangeStart = 'Start date';
  static const String dateRangeEnd = 'End date';
  static const String dateRangeInvalid =
      'Start date must be on or before the end date.';
  static const String dateRangeMissing = 'Choose a start date and an end date.';
  static const String clearAllRecentSearches = 'Clear all';
  static const String recentSearchHint = 'Search history is off';
  static const String recentSearchHintOff =
      'Turn on Search history in Settings to see your recent searches here.';
  static const String removeRecentSearch = 'Remove recent search';
  static const String searchSection = 'Search';
  static const String searchHistory = 'Search history';
  static const String searchHistorySubtitle =
      'Keep up to 20 recent searches on this device only. Off by default.';
  static const String duplicateSkippedReason =
      'This image is already in your archive and was skipped.';

  // Folders.
  static const String libraryViewScreenshots = 'Screenshots';
  static const String libraryViewFolders = 'Folders';
  static const String filter = 'Filter';
  static const String filterTitle = 'Filters';
  static const String apply = 'Apply';
  static const String reset = 'Reset';
  static const String category = 'Category';
  static const String importedDate = 'Imported date';
  static const String favoritesOnly = 'Favorites only';
  static const String filterScopeHint =
      'Filters apply to both Library and Search. Include subfolders needs a specific folder.';
  static const String folders = 'Folders';
  static const String folder = 'Folder';
  static const String unfiled = 'Unfiled';
  static const String newFolder = 'New folder';
  static const String newSubfolder = 'New subfolder';
  static const String renameFolder = 'Rename folder';
  static const String moveFolder = 'Move folder';
  static const String deleteFolder = 'Delete folder';
  static const String folderNameLabel = 'Folder name';
  static const String folderNameDuplicate =
      'A folder with this name already exists here.';
  static const String folderSaved = 'Folder saved.';
  static const String folderCreated = 'Folder created.';
  static const String folderSaveFailed =
      'Could not save the folder. Try again.';
  static const String folderDeleted = 'Folder deleted.';
  static const String folderDeleteFailed =
      'Could not delete this folder. Try again.';
  static const String folderMoved = 'Folder moved.';
  static const String folderMoveFailed =
      'Could not move this folder. Try again.';
  static const String folderDepthLimit =
      'Folders can be nested up to five levels.';
  static const String folderDeleteTitle = 'Delete this folder?';
  static const String folderConflictTitle = 'Folder name conflict';
  static const String folderDeleteConflictTitle = 'Folder name conflict';
  static const String folderDeleteConflictClose = 'Close';
  static const String folderEmptyRoot = 'No folders yet.';
  static const String folderEmptyRootHint =
      'Create a folder to organize screenshots without moving files.';
  static const String folderEmpty = 'This folder is empty.';
  static const String folderEmptyHint =
      'Create a subfolder here, or move screenshots into this folder.';
  static const String folderNoScreenshots =
      'No screenshots are directly in this folder.';
  static const String unfiledEmpty = 'No unfiled screenshots.';
  static const String unfiledEmptyHint = 'Every screenshot is inside a folder.';
  static const String folderActions = 'Folder actions';
  static const String moveToFolder = 'Move to folder';
  static const String moveHere = 'Move here';
  static const String topLevel = 'Top level';
  static const String destination = 'Destination';
  static const String noSubfolders = 'No subfolders here.';
  static const String removeFromFolder = 'Remove from folder';
  static const String folderMovedTo = 'Moved to folder.';
  static const String folderRemoved = 'Removed from folder.';
  static const String folderUpdateFailed =
      'Could not update the folder. Try again.';
  static const String folderPickerNewFolder = 'New folder here';
  static const String subfoldersSection = 'Subfolders';
  static const String folderScreenshotsSection = 'Screenshots in this folder';
  static const String unfiledScreenshotsSection = 'Unfiled screenshots';
  static const String backToFolders = 'Back to folders';
  static const String batchMoveToFolder = 'Move to folder';
  static const String allFolders = 'All folders';
  static const String includeSubfolders = 'Include subfolders';
  static const String folderScopeTitle = 'Search folder';

  static String folderScopeChip(String path) => 'Folder: $path';

  static String batchMovedToFolder(int count) => count == 1
      ? '1 screenshot moved to folder.'
      : '$count screenshots moved to folder.';

  static String batchMovedToUnfiled(int count) => count == 1
      ? '1 screenshot moved to Unfiled.'
      : '$count screenshots moved to Unfiled.';

  static String unfiledCountLabel(int count) => count == 1
      ? '1 unfiled screenshot'
      : '$count unfiled screenshots';

  static String folderActionsFor(String name) => 'Folder actions for $name';

  static String folderDirectSummary(int screenshots, int subfolders) =>
      '${screenshots == 1 ? '1 screenshot here' : '$screenshots screenshots here'}'
      ' · ${subfolders == 1 ? '1 subfolder' : '$subfolders subfolders'}';

  static String folderRecursiveSummary(int screenshots, int subfolders) =>
      'Including subfolders: '
      '${screenshots == 1 ? '1 screenshot' : '$screenshots screenshots'}'
      ' · ${subfolders == 1 ? '1 subfolder' : '$subfolders subfolders'}';

  static String folderDeleteMessage({
    required int screenshots,
    required int subfolders,
    required String? parentName,
  }) {
    final String shots = screenshots == 1
        ? '1 screenshot'
        : '$screenshots screenshots';
    final String folders = subfolders == 1
        ? '1 subfolder'
        : '$subfolders subfolders';
    final String shotDestination = parentName == null
        ? 'Unfiled'
        : 'the parent folder "$parentName"';
    final String folderDestination = parentName == null
        ? 'the top level'
        : 'the parent folder "$parentName"';
    final String shotVerb = screenshots == 1 ? 'moves' : 'move';
    final String folderVerb = subfolders == 1 ? 'moves' : 'move';
    return 'This deletes only the folder. $shots $shotVerb to $shotDestination. '
        '$folders $folderVerb to $folderDestination. Deeper subfolders, '
        'screenshots and their files are kept.';
  }

  static String folderDeleteConflictMessage(List<String> names) =>
      'These subfolders would have the same name as an existing folder at '
      'the destination: ${names.join(', ')}. Rename or move the conflicting '
      'folder first. Nothing was changed.';

  static String folderMoveConflictMessage(List<String> names) =>
      'A folder with this name already exists at the destination: '
      '${names.join(', ')}. Rename one of the folders first. Nothing was changed.';

  static String selectedCount(int count) => '$count selected';

  static String deleteSelectedMessage(int count) => count == 1
      ? 'This removes the app-managed image, its recognized text and related '
            'archive details for 1 screenshot. The original image in your '
            'gallery is not changed. Deletion cannot be undone.'
      : 'This removes the app-managed images, their recognized text and '
            'related archive details for $count screenshots. The original '
            'images in your gallery are not changed. Deletion cannot be undone.';

  static String batchResult(int succeeded, int failed) => failed == 0
      ? '$succeeded done.'
      : '$succeeded done, $failed failed.';

  static String batchDeletedCount(int count) => count == 1
      ? '1 screenshot deleted.'
      : '$count screenshots deleted.';

  static String deleteTagMessage(int count) => count == 1
      ? 'This tag is linked to 1 screenshot. The link is removed; the '
            'screenshot and its data are kept.'
      : 'This tag is linked to $count screenshots. The links are removed; the '
            'screenshots and their data are kept.';

  static String tagsUsedCount(int count, int max) => '$count of $max tags';

  // Import.
  static const String importSuccess = 'Screenshots imported successfully.';
  static const String partialImport = 'Some screenshots need attention.';
  static const String reviewFailedItems = 'Review failed items';
  static const String notEnoughStorage = 'Not enough storage.';
  static const String freeUpSpace = 'Free up space and try again.';
  static const String importFailure = 'Could not import this image.';

  // OCR.
  static const String ocrInProgress = 'Recognizing text…';
  static const String ocrComplete = 'Text recognized.';
  static const String noReadableText = 'No readable text detected.';
  static const String noReadableTextHint =
      'No readable text detected. Your image is still saved.';
  static const String ocrPending = 'Waiting for text recognition.';
  static const String ocrError = 'Text recognition failed.';
  static const String retryOcr = 'Retry text recognition';
  static const String ocrInfo =
      'Text recognition runs on this device using the bundled Latin model. '
      'It works without an internet connection. Results can be inaccurate.';

  // Actions and feedback.
  static const String copyText = 'Copy extracted text';
  static const String textCopied = 'Text copied.';
  static const String share = 'Share';
  static const String delete = 'Delete';
  static const String cancel = 'Cancel';
  static const String save = 'Save';
  static const String retry = 'Retry';
  static const String saveCategory = 'Save category';
  static const String changeCategory = 'Change category';
  static const String deleteTitle = 'Delete this screenshot?';
  static const String genericError = 'Something went wrong.';
  static const String offlineNote = 'Available offline.';

  // Details.
  static const String detailsTitle = 'Screenshot details';
  static const String renameScreenshot = 'Rename screenshot';
  static const String displayNameLabel = 'Display name';
  static const String nameSaved = 'Name saved.';
  static const String nameSaveFailed = 'Could not save the name. Try again.';
  static const String resetToOriginal = 'Reset to original';
  static const String enterName = 'Enter a name.';
  static const String nameTooLong = 'Use 100 characters or fewer.';
  static const String nameControlChars = 'Remove control characters.';
  static const String nameMatch = 'Name match';
  static const String fileNameMatch = 'File name match';
  static const String legacyCategoryMatch = 'Previous category';
  static const String legacyTagMatch = 'Previous tag';
  static const String viewFullImage = 'View full image';
  static const String imageUnavailable = 'Image unavailable.';
  static const String backToLibrary = 'Back to library';
  static const String recognizedText = 'Recognized text';
  static const String importedOn = 'Imported';

  // Library / filters.
  static const String sortNewest = 'Newest first';
  static const String sortOldest = 'Oldest first';
  static const String gridView = 'Grid view';
  static const String listView = 'List view';
  static const String sortBy = 'Sort';

  // Settings.
  static const String settings = 'Settings';
  static const String theme = 'Appearance';
  static const String archiveSection = 'Archive';
  static const String themeLight = 'Light';
  static const String themeDark = 'Dark';
  static const String themeSystem = 'System';
  static const String storagePrivacy = 'Privacy and intelligence';
  static const String ocrInformation = 'Text recognition';
  static const String about = 'About';
  static const String licenses = 'Open source licenses';

  // Onboarding.
  static const String onboarding1Title = 'A home for your screenshots.';
  static const String onboarding1Body =
      'Organize your screenshots without endless gallery scrolling.';
  static const String onboarding2Title = 'Find it by text.';
  static const String onboarding2Body =
      'Search for words inside screenshots using on-device text recognition.';
  static const String onboarding3Title = 'Your data stays yours.';
  static const String onboarding3Body =
      'Core features are designed to use local storage and on-device '
      'recognition without an account or cloud upload.';
  static const String next = 'Next';
  static const String skip = 'Skip';
  static const String getStarted = 'Get started';

  // Archive actions and settings details.
  static const String archiveActions = 'Archive actions';
  static const String copyFailed = 'Could not copy text.';
  static const String shareFailed = 'Could not open the share sheet.';
  static const String deleteDialogMessage =
      'This removes the app-managed image, its recognized text and related '
      'archive details. The original image in your gallery is not changed. '
      'Deletion cannot be undone.';
  static const String deleteSuccess = 'Screenshot deleted.';
  static const String deleteFailed =
      'Could not delete this screenshot. Try again.';
  static const String archiveStorageUsed = 'Archive storage used';
  static const String savedScreenshots = 'Saved screenshots';
  static const String storageUnavailable =
      'Storage information is not available right now.';
  static const String aboutApp = 'About ResiboBai';
  static const String licensesTitle = 'Open source licenses';

  static String searchResultCount(int count) =>
      count == 1 ? '1 result' : '$count results';

  // Preferences keys.
  static const String keyThemeMode = 'theme_mode';
  static const String keyOnboardingCompleted = 'onboarding_completed';
  static const String keyLibraryViewMode = 'library_view_mode';
  static const String keyLibrarySortOrder = 'library_sort_order';
  static const String keySearchHistoryEnabled = 'search_history_enabled';

  // Privacy text (matches verified implementation).
  static const String privacySummary =
      'ResiboBai keeps its archive in this app\'s private storage. '
      'Screenshots you import are copied into the app archive. '
      'Text recognition runs on this device. Core features do not need an account.';
  static const String privacyPermissions =
      'ResiboBai uses the Android system photo picker. It does not request '
      'broad access to your gallery, camera, microphone, location or contacts.';
  static const String privacyDeletion =
      'Deleting a screenshot removes the app-managed copy, its recognized text '
      'and its archive details. The original image in your gallery is not changed. '
      'Deletion cannot be undone in the app.';
  static const String privacyUninstall =
      'Clearing app data or uninstalling ResiboBai removes the local archive. '
      'ResiboBai has no backup or restore feature.';
  static const String privacyBackup =
      'App backup is disabled in the Android manifest, and backup and '
      'device-transfer rules exclude app data. Manufacturer backup tools may '
      'behave differently.';
  static const String privacyNetwork =
      'Core features work offline. The bundled text recognition library may '
      'record operational metrics. No screenshots are sent to a cloud service by ResiboBai.';

  static const String aboutDescription =
      'An offline-first screenshot organizer. Less scrolling. More finding.';
  static const String appVersion = '0.1.0 (build 1)';
}
