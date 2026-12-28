import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/page_frame.dart';
import '../data/image_library.dart';
import '../state/image_tool_controller.dart';
import '../widgets/compare_view.dart';

/// 存在 App 裡的原圖與強化結果。選「再強化一次」會帶著檔案返回。
class ImageLibraryPage extends StatefulWidget {
  const ImageLibraryPage({super.key});

  @override
  State<ImageLibraryPage> createState() => _ImageLibraryPageState();
}

class _ImageLibraryPageState extends State<ImageLibraryPage> {
  late final ImageLibrary _library = context
      .read<ImageToolController>()
      .library;
  late Future<List<LibraryImage>> _entries = _library.list();

  void _reload() => setState(() => _entries = _library.list());

  Future<void> _open(LibraryImage entry) async {
    final result = await Navigator.push<Object>(
      context,
      MaterialPageRoute(builder: (_) => _LibraryImagePage(entry: entry)),
    );
    if (!mounted) return;
    if (result is File) {
      Navigator.pop(context, result);
    } else if (result == true) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('影像庫')),
    body: FutureBuilder(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyState(
            icon: Icons.error_outline,
            title: '無法讀取影像庫',
            action: OutlinedButton(onPressed: _reload, child: const Text('重試')),
          );
        }
        final entries = snapshot.data;
        if (entries == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (entries.isEmpty) {
          return const EmptyState(
            icon: Icons.photo_library_outlined,
            title: '影像庫是空的',
            message: '強化並儲存的照片會和原圖一起收在這裡。',
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            padding: EdgeInsets.fromLTRB(
              PageInsets.of(constraints.maxWidth, 960),
              AppSpacing.xs,
              PageInsets.of(constraints.maxWidth, 960),
              AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisSpacing: AppSpacing.xs,
              crossAxisSpacing: AppSpacing.xs,
            ),
            itemCount: entries.length,
            itemBuilder: (_, i) =>
                _Thumbnail(entry: entries[i], onTap: () => _open(entries[i])),
          ),
        );
      },
    ),
  );
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.entry, required this.onTap});

  final LibraryImage entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: entry.style == null ? '影像' : '${entry.style!.label}強化',
    child: ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Material(
        color: context.palette.surfaceMuted,
        child: Ink.image(
          // 只解碼到縮圖大小，整頁大圖才不會塞滿記憶體。
          image: ResizeImage(
            FileImage(entry.cover),
            width: 360,
            policy: ResizeImagePolicy.fit,
          ),
          fit: BoxFit.cover,
          child: InkWell(onTap: onTap),
        ),
      ),
    ),
  );
}

class _LibraryImagePage extends StatelessWidget {
  const _LibraryImagePage({required this.entry});

  final LibraryImage entry;

  @override
  Widget build(BuildContext context) {
    final original = entry.original;
    final enhanced = entry.enhanced;
    final now = context.read<Clock>()();
    return Scaffold(
      appBar: AppBar(
        title: Text(Formatters.dateTime(entry.modified, now: now)),
        actions: [
          IconButton(
            tooltip: '刪除',
            icon: Icon(Icons.delete_outline, color: context.palette.danger),
            onPressed: () => _delete(context),
          ),
          const SizedBox(width: AppSpacing.xxs),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: original != null && enhanced != null
                      ? _FittedCompare(original: original, enhanced: enhanced)
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: Image.file(entry.cover),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Row(
                    children: [
                      if (original != null)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, original),
                            child: const Text('再強化一次'),
                          ),
                        ),
                      if (original != null && enhanced != null)
                        const SizedBox(width: AppSpacing.sm),
                      if (enhanced != null)
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _export(context, enhanced),
                            child: const Text('存到相簿'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, File file) async {
    final outcome = await context.read<ImageToolController>().export(file);
    if (!context.mounted) return;
    showMessage(
      context,
      outcome == SaveOutcome.gallery ? '已存到相簿' : '無法存到相簿，請確認權限',
    );
  }

  Future<void> _delete(BuildContext context) async {
    final library = context.read<ImageToolController>().library;
    final navigator = Navigator.of(context);
    final ok = await confirm(
      context,
      title: '刪除這張影像？',
      message: '會從 App 的影像庫移除，已存到相簿的不受影響。',
      confirmLabel: '刪除',
      destructive: true,
    );
    if (!ok) return;
    await library.delete(entry);
    navigator.pop(true);
  }
}

/// 以強化結果的比例決定外框，兩張圖才會完全重疊。
class _FittedCompare extends StatefulWidget {
  const _FittedCompare({required this.original, required this.enhanced});

  final File original;
  final File enhanced;

  @override
  State<_FittedCompare> createState() => _FittedCompareState();
}

class _FittedCompareState extends State<_FittedCompare> {
  late final ImageStream _stream;
  late final ImageStreamListener _listener;
  double? _aspectRatio;

  @override
  void initState() {
    super.initState();
    _listener = ImageStreamListener((info, _) {
      final ratio = info.image.width / info.image.height;
      info.dispose();
      if (mounted) setState(() => _aspectRatio = ratio);
    }, onError: (_, _) {});
    _stream = FileImage(widget.enhanced).resolve(ImageConfiguration.empty)
      ..addListener(_listener);
  }

  @override
  void dispose() {
    _stream.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _aspectRatio;
    if (ratio == null) return const CircularProgressIndicator();
    return AspectRatio(
      aspectRatio: ratio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: CompareView(
          original: Image.file(widget.original, fit: BoxFit.fill),
          enhanced: Image.file(widget.enhanced, fit: BoxFit.fill),
        ),
      ),
    );
  }
}
