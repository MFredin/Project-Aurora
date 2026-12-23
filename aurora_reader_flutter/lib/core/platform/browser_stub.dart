/// Outside the browser there are no tabs and storage is not evicted.
bool get displacedByAnotherTab => false;
Future<void> claimTab(Future<void> Function() onDisplaced) async {}
void useThisTab() {}
void reloadPage() {}
void requestPersistentStorage() {}
