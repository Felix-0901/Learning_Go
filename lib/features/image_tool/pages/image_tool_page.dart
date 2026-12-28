import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/page_frame.dart';
import '../domain/enhancement_style.dart';
import '../state/image_tool_controller.dart';
import '../widgets/compare_view.dart';
import '../widgets/raster_image.dart';
import 'image_library_page.dart';

/// 影像強化：選照片、選風格、比較結果後存檔。
class ImageToolPage extends StatefulWidget {
  const ImageToolPage({super.key});

  @override
  State<ImageToolPage> createState() => _ImageToolPageState();
}

class _ImageToolPageState extends State<ImageToolPage> {
  @override
  void initState() {
    super.initState();
    unawaited(context.read<ImageToolController>().recoverLost());
  }

  Future<void> _openLibrary() async {
    final tool = context.read<ImageToolController>();
    final file = await Navigator.push<File>(
      context,
      MaterialPageRoute(builder: (_) => const ImageLibraryPage()),
    );
    if (file != null) await tool.open(file);
  }

  @override
  Widget build(BuildContext context) {
    final tool = context.watch<ImageToolController>();
    return PageFrame(
      title: '影像強化',
      actions: [
        if (tool.isSupported)
          IconButton(
            tooltip: '影像庫',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: _openLibrary,
          ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: tool.isSupported
              ? _Workspace(tool: tool)
              : const Column(
                  children: [
                    Notice(
                      title: '此平台不支援影像強化',
                      message: '模型在裝置端以 ONNX Runtime 執行，請使用手機或桌面版 App。',
                    ),
                    EmptyState(
                      icon: Icons.auto_fix_high_outlined,
                      title: '讓講義與白板照片看得更清楚',
                      message: '在 App 上選一張照片與強化風格，左右滑動比較前後差異，再存回相簿。',
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Workspace extends StatelessWidget {
  const _Workspace({required this.tool});

  final ImageToolController tool;

  @override
  Widget build(BuildContext context) {
    final error = tool.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          Notice(tone: NoticeTone.error, title: error),
          const SizedBox(height: AppSpacing.md),
        ],
        switch (tool.state) {
          NoImage() => _Picker(tool: tool),
          ImageReady(:final photo) => _Setup(tool: tool, photo: photo),
          Enhancing(:final photo) => _Setup(
            tool: tool,
            photo: photo,
            running: true,
          ),
          final Enhanced state => _Result(tool: tool, state: state),
        },
      ],
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({required this.tool});

  final ImageToolController tool;

  @override
  Widget build(BuildContext context) {
    if (tool.isLoading) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return EmptyState(
      icon: Icons.auto_fix_high_outlined,
      title: '讓講義與白板照片看得更清楚',
      message: '選一張照片開始。所有運算都在裝置上完成，照片不會上傳。',
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: tool.pickFromGallery,
            icon: const Icon(Icons.image_outlined),
            label: Text(tool.hasCamera ? '從相簿選擇' : '選擇照片'),
          ),
          if (tool.hasCamera) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: tool.takePhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('拍一張'),
            ),
          ],
        ],
      ),
    );
  }
}

/// 照片外框：依原始比例，但不超過畫面一半高度，讓下方控制項看得到。
class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({required this.aspectRatio, required this.child});

  final double aspectRatio;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.5,
    ),
    child: Center(
      heightFactor: 1,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: ColoredBox(color: context.palette.surfaceMuted, child: child),
        ),
      ),
    ),
  );
}

class _Setup extends StatelessWidget {
  const _Setup({required this.tool, required this.photo, this.running = false});

  final ImageToolController tool;
  final SelectedPhoto photo;
  final bool running;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _PhotoFrame(
        aspectRatio: photo.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RasterImage(photo.preview),
            if (running)
              const Align(
                alignment: Alignment.bottomCenter,
                child: LinearProgressIndicator(minHeight: 4),
              ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      const SectionHeader('強化風格'),
      _StyleList(tool: tool, photo: photo, enabled: !running),
      const SizedBox(height: AppSpacing.md),
      FilledButton(
        onPressed: running ? null : tool.enhance,
        child: Text(running ? '強化中，約需幾秒…' : '開始強化'),
      ),
      const SizedBox(height: AppSpacing.xs),
      TextButton(
        onPressed: running ? null : tool.clear,
        child: const Text('換一張照片'),
      ),
    ],
  );
}

class _StyleList extends StatelessWidget {
  const _StyleList({
    required this.tool,
    required this.photo,
    required this.enabled,
  });

  final ImageToolController tool;
  final SelectedPhoto photo;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RadioGroup<EnhancementStyle>(
      groupValue: tool.style,
      onChanged: (style) {
        if (style != null) tool.selectStyle(style);
      },
      child: Column(
        children: [
          for (final (i, style) in EnhancementStyle.values.indexed) ...[
            if (i > 0) const Divider(indent: 36),
            // 單選圓圈在觸控範圍內置中，往左推 8 讓圓圈對齊頁面留白。
            Transform.translate(
              offset: const Offset(-8, 0),
              child: RadioListTile<EnhancementStyle>(
                value: style,
                enabled: enabled,
                contentPadding: EdgeInsets.zero,
                title: Row(
                  children: [
                    Text(style.label),
                    if (style == photo.suggestedStyle) ...[
                      const SizedBox(width: AppSpacing.xs),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.accentSoft,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          child: Text(
                            '適合這張',
                            style: context.text.labelSmall?.copyWith(
                              color: p.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                subtitle: Text(style.description),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.tool, required this.state});

  final ImageToolController tool;
  final Enhanced state;

  Future<void> _save(BuildContext context) async {
    final outcome = await tool.save();
    if (!context.mounted) return;
    showMessage(context, switch (outcome) {
      SaveOutcome.gallery => '已存到相簿與影像庫',
      SaveOutcome.libraryOnly => '已存到 App 的影像庫',
      SaveOutcome.failed => '儲存失敗，請確認裝置的儲存空間',
    });
  }

  @override
  Widget build(BuildContext context) {
    final photo = state.photo;
    final percent = (tool.strength * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PhotoFrame(
          aspectRatio: photo.aspectRatio,
          child: CompareView(
            original: RasterImage(photo.preview),
            enhanced: Image.memory(
              state.result.jpeg,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
            enhancedOpacity: tool.strength,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SectionHeader(
          '強度',
          trailing: Text(
            '${state.result.style.label}・$percent%',
            style: context.text.labelMedium?.copyWith(
              color: context.palette.inkSecondary,
            ),
          ),
        ),
        Slider(
          // 讓軌道兩端對齊頁面留白。
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          value: tool.strength,
          divisions: 20,
          label: '$percent%',
          onChanged: state.saving ? null : tool.setStrength,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: state.saving ? null : tool.backToStyles,
                child: const Text('換風格'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton(
                onPressed: state.saving || tool.strength == 0
                    ? null
                    : () => _save(context),
                child: Text(state.saving ? '輸出中…' : '儲存'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          onPressed: state.saving ? null : tool.clear,
          child: const Text('換一張照片'),
        ),
      ],
    );
  }
}
