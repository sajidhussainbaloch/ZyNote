/// Which notes are shown in the main list.
sealed class NoteView {
  const NoteView();
}

class AllNotesView extends NoteView {
  const AllNotesView();
}

class PinnedView extends NoteView {
  const PinnedView();
}

class TrashView extends NoteView {
  const TrashView();
}

class FolderView extends NoteView {
  final String folderId;
  final String folderName;

  const FolderView({required this.folderId, required this.folderName});
}
