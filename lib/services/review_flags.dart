// UC07 (needs review): decides when the review screen offers "Save and check later". Plain Dart.

/// True when a new scan should offer "Save and check later" next to "Save": the number checks found
/// something ([hasWarnings]), the offline fallback read the receipt instead of the AI ([fromFallback]), or the
/// user chose "Use anyway" on the photo quality dialog ([usedPhotoAnyway]). Manual entries and edits of saved
/// transactions ([isNewScan] false) only get Save.
bool offerCheckLater(
        {required bool isNewScan,
        required bool hasWarnings,
        required bool fromFallback,
        required bool usedPhotoAnyway}) =>
    isNewScan && (hasWarnings || fromFallback || usedPhotoAnyway);
