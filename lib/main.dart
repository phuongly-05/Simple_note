import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:signature/signature.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    // Firebase not configured for this platform yet or initialization failed.
  }
  runApp(const SimpleNoteApp());
}

class DrawingScreen extends StatefulWidget {
  const DrawingScreen({super.key});

  @override
  State<DrawingScreen> createState() => _DrawingScreenState();
}

class VideoPreviewDialog extends StatefulWidget {
  final Attachment attachment;
  const VideoPreviewDialog({super.key, required this.attachment});

  @override
  State<VideoPreviewDialog> createState() => _VideoPreviewDialogState();
}

class _VideoPreviewDialogState extends State<VideoPreviewDialog> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    final a = widget.attachment;
    if (a.bytes != null) {
      final uri = Uri.dataFromBytes(a.bytes!, mimeType: 'video/mp4').toString();
      _controller = VideoPlayerController.network(uri)
        ..initialize().then((_) => setState(() {}))
        ..setLooping(false);
    } else if (a.path != null) {
      _controller = VideoPlayerController.file(File(a.path!))
        ..initialize().then((_) => setState(() {}))
        ..setLooping(false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: 400,
        height: 300,
        child: _controller == null
            ? const Center(child: Text('No video'))
            : Column(
                children: [
                  if (_controller!.value.isInitialized)
                    AspectRatio(
                      aspectRatio: _controller!.value.aspectRatio,
                      child: VideoPlayer(_controller!),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: Icon(
                          _controller!.value.isPlaying
                              ? Icons.pause
                              : Icons.play_arrow,
                        ),
                        onPressed: () => setState(() {
                          _controller!.value.isPlaying
                              ? _controller!.pause()
                              : _controller!.play();
                        }),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class AudioPreviewDialog extends StatefulWidget {
  final Attachment attachment;
  const AudioPreviewDialog({super.key, required this.attachment});

  @override
  State<AudioPreviewDialog> createState() => _AudioPreviewDialogState();
}

class _AudioPreviewDialogState extends State<AudioPreviewDialog> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = widget.attachment;
    try {
      if (a.bytes != null) {
        final uri = Uri.dataFromBytes(
          a.bytes!,
          mimeType: 'audio/mpeg',
        ).toString();
        await _player.setUrl(uri);
      } else if (a.path != null) {
        await _player.setFilePath(a.path!);
      }
    } catch (e) {
      // ignore
    }
    setState(() {});
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: 300,
        height: 120,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: Icon(_player.playing ? Icons.pause : Icons.play_arrow),
              onPressed: () async {
                if (_player.playing) {
                  await _player.pause();
                } else {
                  await _player.play();
                }
                setState(() {});
              },
            ),
            Text(_player.playing ? 'Playing' : 'Paused'),
          ],
        ),
      ),
    );
  }
}

class _DrawingScreenState extends State<DrawingScreen> {
  final SignatureController _controller = SignatureController(
    penStrokeWidth: 4,
    penColor: Colors.black,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final bytes = await _controller.toPngBytes();
    if (bytes == null) return;
    if (kIsWeb) {
      Navigator.pop(context, bytes);
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/drawing_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bytes);
    Navigator.pop(context, file.path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Draw'),
        actions: [IconButton(icon: const Icon(Icons.check), onPressed: _save)],
      ),
      body: Signature(controller: _controller, backgroundColor: Colors.white),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _controller.clear()),
        child: const Icon(Icons.clear),
      ),
    );
  }
}

class SimpleNoteApp extends StatefulWidget {
  const SimpleNoteApp({super.key});

  @override
  State<SimpleNoteApp> createState() => _SimpleNoteAppState();
}

class _SimpleNoteAppState extends State<SimpleNoteApp> {
  Color _seedColor = Colors.teal;

  void setSeedColor(Color c) => setState(() => _seedColor = c);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simple Note',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _seedColor),
      ),
      home: const HomeScreen(),
    );
  }
}

class Attachment {
  final String type; // image, video, audio, drawing, file
  final String? path;
  final Uint8List? bytes;

  Attachment({required this.type, this.path, this.bytes});
}

class Note {
  final String title;
  final String content;
  final DateTime createdAt;
  final int? colorValue;
  final List<Attachment> attachments;

  Note({
    required this.title,
    required this.content,
    DateTime? createdAt,
    this.colorValue,
    List<Attachment>? attachments,
  }) : createdAt = createdAt ?? DateTime.now(),
       attachments = attachments ?? [];

  Note copyWith({
    String? title,
    String? content,
    int? colorValue,
    List<Attachment>? attachments,
  }) {
    return Note(
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt,
      colorValue: colorValue ?? this.colorValue,
      attachments: attachments ?? this.attachments,
    );
  }
}

String _formatDateTime(DateTime dt) {
  final d = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Note> _notes = [];
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  List<Note> get _visibleNotes {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _notes;
    return _notes.where((n) {
      return n.title.toLowerCase().contains(q) ||
          n.content.toLowerCase().contains(q);
    }).toList();
  }

  Route<Map<String, dynamic>> _createRoute(Widget page) {
    return PageRouteBuilder<Map<String, dynamic>>(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final tween = Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeInOut));
        final fade = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn));
        return SlideTransition(
          position: animation.drive(tween),
          child: FadeTransition(opacity: animation.drive(fade), child: child),
        );
      },
    );
  }

  Future<void> _openAddEdit({Note? note, int? index}) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      _createRoute(AddEditNoteScreen(note: note, index: index)),
    );

    if (result == null) return;

    if (result['deleted'] == true && result['index'] != null) {
      setState(() => _notes.removeAt(result['index'] as int));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Note deleted')));
      return;
    }

    final returnedNote = result['note'] as Note?;
    final returnedIndex = result['index'] as int?;

    if (returnedNote != null) {
      setState(() {
        if (returnedIndex != null) {
          _notes[returnedIndex] = returnedNote;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Note updated')));
        } else {
          _notes.insert(0, returnedNote);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Note added')));
        }
      });
    }
  }

  void _confirmDelete(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm delete'),
        content: const Text('Are you sure you want to delete this note?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() => _notes.removeAt(index));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Note deleted')));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const Text('Simple Note')),
      body: _notes.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.note_outlined, size: 64),
                  SizedBox(height: 12),
                  Text('No notes yet. Tap + to add one.'),
                ],
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search notes',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () => setState(() {
                                _searchController.clear();
                              }),
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _visibleNotes.length,
                    itemBuilder: (context, i) {
                      final note = _visibleNotes[i];
                      return Dismissible(
                        key: Key(
                          '${note.createdAt.toIso8601String()}-$i-${note.title}',
                        ),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Theme.of(context).colorScheme.errorContainer,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: Icon(
                            Icons.delete,
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                        ),
                        onDismissed: (direction) {
                          late final Note removedNote;
                          late final int removedIndex;
                          setState(() {
                            removedNote = note;
                            removedIndex = _notes.indexWhere(
                              (n) =>
                                  n.createdAt == note.createdAt &&
                                  n.title == note.title &&
                                  n.content == note.content,
                            );
                            if (removedIndex >= 0)
                              _notes.removeAt(removedIndex);
                          });
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Note deleted'),
                              action: SnackBarAction(
                                label: 'Undo',
                                onPressed: () {
                                  setState(() {
                                    if (removedIndex >= 0 &&
                                        removedIndex <= _notes.length) {
                                      _notes.insert(removedIndex, removedNote);
                                    } else {
                                      _notes.insert(0, removedNote);
                                    }
                                  });
                                },
                              ),
                            ),
                          );
                        },
                        child: Card(
                          elevation: 2,
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            title: Text(
                              note.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  note.content,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _formatDateTime(note.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            onTap: () {
                              final originalIndex = _notes.indexWhere(
                                (n) =>
                                    n.createdAt == note.createdAt &&
                                    n.title == note.title &&
                                    n.content == note.content,
                              );
                              _openAddEdit(
                                note: note,
                                index: originalIndex >= 0
                                    ? originalIndex
                                    : null,
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAddEdit(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class AddEditNoteScreen extends StatefulWidget {
  final Note? note;
  final int? index;

  const AddEditNoteScreen({super.key, this.note, this.index});

  @override
  State<AddEditNoteScreen> createState() => _AddEditNoteScreenState();
}

class _AddEditNoteScreenState extends State<AddEditNoteScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late DateTime _createdAt;
  int? _colorValue;
  final List<Attachment> _attachments = [];
  final ImagePicker _imagePicker = ImagePicker();
  final Record _recorder = Record();
  bool _isRecording = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? '');
    _contentController = TextEditingController(
      text: widget.note?.content ?? '',
    );
    _createdAt = widget.note?.createdAt ?? DateTime.now();
    _colorValue = widget.note?.colorValue;
    if (widget.note?.attachments != null) {
      _attachments.addAll(widget.note!.attachments);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty && content.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final note = Note(
      title: title.isEmpty ? 'Untitled' : title,
      content: content,
      createdAt: _createdAt,
      colorValue: _colorValue,
      attachments: List.from(_attachments),
    );
    Navigator.pop(context, {'note': note, 'index': widget.index});
  }

  Future<void> _pickFile(String kind) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (result == null) return;
      final file = result.files.single;
      String type = 'file';
      final name = (file.name ?? '').toLowerCase();
      if (name.endsWith('.png') ||
          name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.gif'))
        type = 'image';
      if (name.endsWith('.mp4') ||
          name.endsWith('.mov') ||
          name.endsWith('.avi'))
        type = 'video';
      if (name.endsWith('.mp3') ||
          name.endsWith('.m4a') ||
          name.endsWith('.wav') ||
          name.endsWith('.aac'))
        type = 'audio';

      if (kIsWeb || file.bytes != null) {
        setState(() {
          _attachments.add(Attachment(type: type, bytes: file.bytes));
        });
      } else {
        final path = file.path;
        if (path == null) return;
        setState(() {
          _attachments.add(Attachment(type: type, path: path));
        });
      }
    } catch (e) {
      // ignore errors
    }
  }

  Future<void> _captureImage() async {
    try {
      final XFile? picked = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (picked == null) return;
      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        setState(
          () => _attachments.add(Attachment(type: 'image', bytes: bytes)),
        );
      } else {
        setState(
          () => _attachments.add(Attachment(type: 'image', path: picked.path)),
        );
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _captureVideo() async {
    try {
      final XFile? picked = await _imagePicker.pickVideo(
        source: ImageSource.camera,
      );
      if (picked == null) return;
      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        setState(
          () => _attachments.add(Attachment(type: 'video', bytes: bytes)),
        );
      } else {
        setState(
          () => _attachments.add(Attachment(type: 'video', path: picked.path)),
        );
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _toggleRecording() async {
    try {
      if (_isRecording) {
        final path = await _recorder.stop();
        setState(() => _isRecording = false);
        if (path != null) {
          setState(
            () => _attachments.add(Attachment(type: 'audio', path: path)),
          );
        }
      } else {
        final has = await _recorder.hasPermission();
        if (!has) return;
        final dir = await getTemporaryDirectory();
        final filePath =
            '${dir.path}/rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _recorder.start(path: filePath, encoder: AudioEncoder.aacLc);
        setState(() => _isRecording = true);
      }
    } catch (e) {
      // ignore
    }
  }

  Future<void> _pickDrawing() async {
    final res = await Navigator.of(
      context,
    ).push<dynamic>(MaterialPageRoute(builder: (_) => const DrawingScreen()));
    if (res == null) return;
    if (res is Uint8List) {
      setState(() => _attachments.add(Attachment(type: 'drawing', bytes: res)));
    } else if (res is String) {
      setState(() => _attachments.add(Attachment(type: 'drawing', path: res)));
    }
  }

  Future<void> _pickColor() async {
    Color current = _colorValue != null
        ? Color(_colorValue!)
        : Theme.of(context).colorScheme.primary;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pick a color'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: current,
            onColorChanged: (c) => current = c,
            showLabel: false,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() => _colorValue = current.value);
              // apply globally for the app
              final appState = context
                  .findAncestorStateOfType<_SimpleNoteAppState>();
              appState?.setSeedColor(current);
              Navigator.pop(context);
            },
            child: const Text('Select'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete note'),
        content: const Text('Delete this note? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      Navigator.pop(context, {'deleted': true, 'index': widget.index});
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.note != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Note' : 'Add Note'),
        actions: [
          if (isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _confirmDelete,
              tooltip: 'Delete',
            ),
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _save,
            tooltip: 'Save',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Created: ${_formatDateTime(_createdAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.color_lens,
                    color: _colorValue != null ? Color(_colorValue!) : null,
                  ),
                  onPressed: _pickColor,
                  tooltip: 'Pick color',
                ),
                IconButton(
                  icon: const Icon(Icons.camera_alt),
                  onPressed: _captureImage,
                  tooltip: 'Capture photo',
                ),
                IconButton(
                  icon: const Icon(Icons.videocam_outlined),
                  onPressed: _captureVideo,
                  tooltip: 'Capture video',
                ),
                IconButton(
                  icon: const Icon(Icons.image),
                  onPressed: () => _pickFile('image'),
                  tooltip: 'Add image from files',
                ),
                IconButton(
                  icon: const Icon(Icons.video_file),
                  onPressed: () => _pickFile('video'),
                  tooltip: 'Add video from files',
                ),
                IconButton(
                  icon: _isRecording
                      ? const Icon(Icons.stop)
                      : const Icon(Icons.mic),
                  onPressed: _toggleRecording,
                  tooltip: _isRecording ? 'Stop recording' : 'Record audio',
                ),
                IconButton(
                  icon: const Icon(Icons.brush),
                  onPressed: _pickDrawing,
                  tooltip: 'Drawing',
                ),
              ],
            ),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TextField(
                controller: _contentController,
                decoration: const InputDecoration(
                  labelText: 'Content',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                maxLines: null,
                expands: true,
                keyboardType: TextInputType.multiline,
              ),
            ),
            if (_attachments.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _attachments.length,
                  itemBuilder: (context, i) {
                    final a = _attachments[i];
                    Widget child;
                    if (a.type == 'image' || a.type == 'drawing') {
                      if (a.bytes != null) {
                        child = Image.memory(
                          a.bytes!,
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        );
                      } else if (a.path != null) {
                        child = Image.file(
                          File(a.path!),
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        );
                      } else {
                        child = Container(
                          width: 100,
                          height: 100,
                          color: Colors.black12,
                        );
                      }
                    } else if (a.type == 'video') {
                      child = Container(
                        width: 100,
                        height: 100,
                        color: Colors.black12,
                        child: const Icon(Icons.videocam),
                      );
                    } else if (a.type == 'audio') {
                      child = Container(
                        width: 100,
                        height: 100,
                        color: Colors.black12,
                        child: const Icon(Icons.audiotrack),
                      );
                    } else {
                      child = Container(
                        width: 100,
                        height: 100,
                        color: Colors.black12,
                        child: const Icon(Icons.insert_drive_file),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Stack(
                        children: [
                          InkWell(
                            onTap: () {
                              if (a.type == 'image' || a.type == 'drawing') {
                                showDialog(
                                  context: context,
                                  builder: (_) => Dialog(
                                    child: a.bytes != null
                                        ? Image.memory(a.bytes!)
                                        : a.path != null
                                        ? Image.file(File(a.path!))
                                        : const SizedBox.shrink(),
                                  ),
                                );
                              } else if (a.type == 'video') {
                                showDialog(
                                  context: context,
                                  builder: (_) =>
                                      VideoPreviewDialog(attachment: a),
                                );
                              } else if (a.type == 'audio') {
                                showDialog(
                                  context: context,
                                  builder: (_) =>
                                      AudioPreviewDialog(attachment: a),
                                );
                              }
                            },
                            child: child,
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () =>
                                  setState(() => _attachments.removeAt(i)),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _save,
        child: const Icon(Icons.check),
      ),
    );
  }
}
