pub type Deletion {
  UndoWindow(Int)
  Deleting
  DeleteFailed
  /// The page closed during the undo window or before the server answered.
  /// The deletion is restored from storage and sent again once bookmarks load.
  Interrupted
}
