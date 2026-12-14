part of 'photo_editor_screen.dart';

/// حوار إضافة النص — اتقصّ زي ما هو.
class _TextAnnotationDialog extends StatefulWidget {
  final String initial;
  final bool isNew;
  const _TextAnnotationDialog({required this.initial, required this.isNew});

  @override
  State<_TextAnnotationDialog> createState() => _TextAnnotationDialogState();
}
class _TextAnnotationDialogState extends State<_TextAnnotationDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        l10n.editorTextDialogTitle,
        style:
            const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        maxLength: 200,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: l10n.editorTextHint,
          hintStyle: const TextStyle(color: Colors.white38),
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(
            widget.isNew ? l10n.editorAddText : l10n.editorEditText,
            style: TextStyle(
              color: ThalabTheme.foxOrange,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
