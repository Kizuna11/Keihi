// UC02 (transactions list): the extra list filters (needs review, tax relief), kept apart from the UI for tests.
import '../models/txn.dart';

/// Transactions saved with "Save and check later" and not marked as checked yet.
List<Txn> needingReview(Iterable<Txn> txns) => [for (final t in txns) if (t.needsReview) t];
