import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_exception.dart';
import '../api/models.dart';
import '../session.dart';
import '../theme.dart';
import '../validators.dart';
import '../widgets/common.dart';
import '../widgets/post_image.dart';
import '../widgets/publish_overlay.dart';
import 'auth_screen.dart';

/// Новая история или редактирование своей.
///
/// Текст и картинка отправляются двумя запросами подряд:
/// сначала POST /posts (или PATCH), затем POST /posts/{id}/image.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.existing, required this.onSaved});

  final PostDetail? existing;

  /// Вызывается после каждого успешного ответа сервера.
  final void Function(SavedPost post) onSaved;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _content = TextEditingController(text: widget.existing?.content);

  // То, что уже сохранено на сервере.
  late int? _postId = widget.existing?.id;
  late String _savedTitle = widget.existing?.title ?? '';
  late String _savedContent = widget.existing?.content ?? '';
  late String? _savedImagePath = widget.existing?.imagePath;

  Uint8List? _image;
  String _imageName = 'image.jpg';

  bool _busy = false;
  PublishStage _stage = PublishStage.text;
  final _progress = ValueNotifier<double>(0);

  bool get _dirty =>
      _image != null ||
      _title.text != _savedTitle ||
      _content.text != _savedContent;

  @override
  void initState() {
    super.initState();
    _title.addListener(_onTextChanged);
    _content.addListener(_onTextChanged);
  }

  void _onTextChanged() => setState(() {});

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    FocusScope.of(context).unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Из галереи'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Сделать фото'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      // Уменьшаем фото на телефоне: быстрее загрузка и меньше нагрузка.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final extension = imageExtension(bytes);
      if (extension == null) {
        showMessage(context, 'Разрешены только JPEG, PNG и WEBP.');
      } else if (bytes.length > maxImageBytes) {
        showMessage(context, 'Картинка больше 5 МБ. Выберите другую.');
      } else {
        setState(() {
          _image = bytes;
          _imageName = 'image.$extension';
        });
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Не удалось открыть фото. Проверьте разрешения.');
      }
    }
  }

  Future<void> _publish() async {
    if (_busy) return;
    final problem =
        validateTitle(_title.text) ?? validateContent(_content.text);
    if (problem != null) {
      showMessage(context, problem);
      return;
    }
    if (!await ensureSignedIn(context) || !mounted) return;

    FocusScope.of(context).unfocus();
    final api = AppScope.read(context).api;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final title = _title.text.trim();
    final content = _content.text.trimRight();
    final image = _image;
    var textSaved = false;

    setState(() {
      _busy = true;
      _stage = PublishStage.text;
      _progress.value = 0;
    });

    try {
      // Запрос 1: текст.
      final id = _postId;
      if (id == null) {
        _remember(await api.createPost(title, content));
      } else if (title != _savedTitle || content != _savedContent) {
        _remember(
          await api.updatePost(
            id,
            title: title != _savedTitle ? title : null,
            content: content != _savedContent ? content : null,
          ),
        );
      }
      textSaved = true;
      if (!mounted) return;

      // Запрос 2: картинка.
      if (image != null) {
        setState(() => _stage = PublishStage.image);
        final saved = await api.uploadPostImage(
          _postId!,
          image,
          _imageName,
          onProgress: (value) {
            if (mounted) _progress.value = value;
          },
        );
        _remember(saved);
        _image = null;
      }

      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.existing == null
                ? 'История опубликована'
                : 'Изменения сохранены',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, _explain(error, textSaved: textSaved));
    }
  }

  String _explain(Object error, {required bool textSaved}) {
    final message = errorText(error);
    if (textSaved) {
      return 'Текст сохранён, а картинка не загрузилась. $message';
    }
    final noAnswer = error is ApiException && error.statusCode == null;
    if (noAnswer && _postId == null) {
      return '$message Перед повтором проверьте ленту, чтобы не создать дубль.';
    }
    return message;
  }

  void _remember(SavedPost post) {
    _postId = post.id;
    _savedTitle = post.title;
    _savedContent = post.content;
    _savedImagePath = post.imagePath;
    // Поля показывают то, что сохранил сервер.
    if (mounted) {
      _title.text = post.title;
      _content.text = post.content;
    }
    widget.onSaved(post);
  }

  Future<void> _confirmExit() async {
    final navigator = Navigator.of(context);
    final leave = await confirm(
      context,
      title: 'Выйти без сохранения?',
      message: 'Несохранённые изменения пропадут.',
      action: 'Выйти',
    );
    if (leave && mounted) navigator.pop();
  }

  String get _buttonText {
    if (_postId == null) return 'Опубликовать';
    // Текст уже на сервере, осталась только картинка.
    if (widget.existing == null && _image != null) return 'Загрузить фото';
    return 'Сохранить';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy && !_dirty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_busy) _confirmExit();
      },
      child: Stack(
        children: [
          Scaffold(
            appBar: AppBar(
              actions: [
                IconButton(
                  tooltip: 'Добавить фото',
                  onPressed: _pickImage,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                ),
                const SizedBox(width: 4),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                  ),
                  onPressed: _busy ? null : _publish,
                  child: Text(_buttonText),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: _form(),
          ),
          if (_busy)
            PublishOverlay(stage: _stage, progress: _progress, image: _image),
        ],
      ),
    );
  }

  Widget _form() {
    final image = _image;
    final savedImage = _savedImagePath;
    final api = AppScope.read(context).api;
    final titleLength = _title.text.trim().runes.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        TextField(
          controller: _title,
          maxLines: null,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(
            fontFamily: serif,
            fontSize: 30,
            height: 1.25,
            fontWeight: FontWeight.w700,
          ),
          decoration: const InputDecoration(
            hintText: 'Заголовок',
            hintStyle: TextStyle(color: Color(0xFFB3B3B1)),
            border: InputBorder.none,
          ),
        ),
        Text(
          '$titleLength / 70 (минимум 7)',
          style: TextStyle(
            fontSize: 12,
            color: titleLength > 70 ? AppColors.red : AppColors.muted,
          ),
        ),
        const SizedBox(height: 16),
        if (image != null || savedImage != null) ...[
          LayoutBuilder(
            builder: (context, box) {
              final height = box.maxWidth * 0.6;
              return Stack(
                children: [
                  if (image != null)
                    Image.memory(
                      image,
                      width: box.maxWidth,
                      height: height,
                      fit: BoxFit.cover,
                    )
                  else
                    PostImage(
                      url: api.imageUrl(savedImage!),
                      width: box.maxWidth,
                      height: height,
                    ),
                  if (image != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.filled(
                        tooltip: 'Убрать фото',
                        onPressed: () => setState(() => _image = null),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _content,
          maxLines: null,
          minLines: 10,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(fontFamily: serif, fontSize: 19, height: 1.6),
          decoration: const InputDecoration(
            hintText: 'Расскажите вашу историю…',
            hintStyle: TextStyle(color: Color(0xFFB3B3B1)),
            border: InputBorder.none,
          ),
        ),
      ],
    );
  }
}
