import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/auth_api.dart';
import '../../services/banner_admin_api.dart';
import '../../services/home_api.dart';
import '../shared/home_media.dart';

class BannerAdminScreen extends StatefulWidget {
  const BannerAdminScreen({super.key});

  @override
  State<BannerAdminScreen> createState() => _BannerAdminScreenState();
}

class _BannerAdminScreenState extends State<BannerAdminScreen> {
  static const _blue = Color(0xFF064CCD);
  final _scroll = ScrollController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _headline = TextEditingController();
  final _subheadline = TextEditingController();
  String? _token;
  int? _editingId;
  String? _existingImage;
  List<Map<String, dynamic>> _banners = const [];
  String? _listError;
  bool _loadingBanners = false;
  String? _filename;
  Uint8List? _image;
  bool _busy = false;
  bool _picking = false;

  bool get _bannerActionsLocked => _busy || _picking || _loadingBanners;

  @override
  void dispose() {
    _scroll.dispose();
    _email.dispose();
    _password.dispose();
    _headline.dispose();
    _subheadline.dispose();
    super.dispose();
  }

  void _notice(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signIn() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (email.isEmpty || _password.text.isEmpty) {
      _notice('Enter your admin email and password.');
      return;
    }
    setState(() => _busy = true);
    try {
      final token = await BannerAdminApi.signIn(email, _password.text);
      if (!mounted) return;
      _password.clear();
      setState(() => _token = token);
      await _loadBanners();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImage() async {
    if (_bannerActionsLocked) return;
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      final extension = file.name.split('.').last.toLowerCase();
      if (!const ['png', 'jpg', 'jpeg', 'gif', 'webp'].contains(extension)) {
        _notice('Choose a JPG, PNG, GIF, or WebP image.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _filename = file.name;
        _image = bytes;
      });
    } catch (_) {
      if (mounted) _notice('Could not open the selected image.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _loadBanners() async {
    final token = _token;
    if (token == null || _loadingBanners) return;
    setState(() {
      _loadingBanners = true;
      _listError = null;
    });
    try {
      final banners = await BannerAdminApi.list(token);
      if (mounted) setState(() => _banners = banners);
    } on ApiException catch (error) {
      if (mounted) setState(() => _listError = error.message);
    } finally {
      if (mounted) setState(() => _loadingBanners = false);
    }
  }

  void _resetForm() {
    _headline.clear();
    _subheadline.clear();
    setState(() {
      _editingId = null;
      _existingImage = null;
      _image = null;
      _filename = null;
    });
  }

  Future<void> _publish() async {
    final token = _token;
    if (_bannerActionsLocked || token == null) return;
    final headline = _headline.text.trim();
    final id = _editingId;
    if (headline.isEmpty) {
      _notice('Enter a banner title.');
      return;
    }
    if (id == null && _image == null) {
      _notice('Choose a banner image.');
      return;
    }
    setState(() => _busy = true);
    try {
      await BannerAdminApi.save(
        token: token,
        id: id,
        headline: headline,
        subheadline: _subheadline.text.trim(),
        image: _image,
        filename: _filename,
      );
      if (!mounted) return;
      _resetForm();
      _notice(id == null ? 'Banner created.' : 'Banner updated.');
      await _loadBanners();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(int id) async {
    final token = _token;
    if (_bannerActionsLocked || token == null) return;
    setState(() => _busy = true);
    try {
      final banner = await BannerAdminApi.details(token, id);
      if (!mounted) return;
      _headline.text = banner['headline']?.toString() ?? '';
      _subheadline.text = banner['subheadline']?.toString() ?? '';
      setState(() {
        _editingId = id;
        _existingImage = HomeApi.mediaUrl(banner['image_path']);
        _image = null;
        _filename = null;
      });
      if (_scroll.hasClients) {
        await _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(int id, String headline) async {
    final token = _token;
    if (_bannerActionsLocked || token == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete banner?'),
        content: Text('“$headline” will be removed from Home.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _bannerActionsLocked) return;
    setState(() => _busy = true);
    try {
      await BannerAdminApi.delete(token, id);
      if (!mounted) return;
      if (_editingId == id) _resetForm();
      _notice('Banner deleted.');
      await _loadBanners();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _token != null;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 530),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
              children: [
                Text(
                  signedIn
                      ? (_editingId == null ? 'Create Banner' : 'Edit Banner')
                      : 'Admin sign-in',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                if (signedIn) ...[
                  ..._form(),
                  const SizedBox(height: 24),
                  ..._bannerList(),
                ] else
                  ..._login(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _login() => [
    TextField(
      controller: _email,
      enabled: !_busy,
      keyboardType: TextInputType.emailAddress,
      decoration: _field('Admin email'),
    ),
    const SizedBox(height: 12),
    TextField(
      controller: _password,
      enabled: !_busy,
      obscureText: true,
      decoration: _field('Password'),
      onSubmitted: (_) => _signIn(),
    ),
    const SizedBox(height: 16),
    _button(_busy ? 'Signing in…' : 'Sign in', _busy ? null : _signIn),
  ];

  List<Widget> _form() => [
    const Text('Banner Title'),
    const SizedBox(height: 8),
    TextField(
      controller: _headline,
      enabled: !_busy,
      maxLength: 100,
      decoration: _field('Enter banner title'),
    ),
    const SizedBox(height: 8),
    TextField(
      controller: _subheadline,
      enabled: !_busy,
      decoration: _field('Subheadline (optional)'),
    ),
    const SizedBox(height: 20),
    const Text('Upload Banner Image'),
    const Text('Recommended size: 360 × 187 px (JPG, PNG, WebP)'),
    const SizedBox(height: 8),
    Material(
      color: const Color(0xFFF6F7FC),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFCBCBD0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _bannerActionsLocked ? null : _pickImage,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Icon(Icons.upload_file_outlined, color: _blue),
              const SizedBox(height: 6),
              Text(
                _filename ??
                    (_editingId == null ? 'Upload Image' : 'Replace Image'),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
    if (_image != null || _existingImage != null) ...[
      const SizedBox(height: 20),
      const Text('Preview'),
      const SizedBox(height: 8),
      AspectRatio(
        aspectRatio: HomeBanners.aspectRatio,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: _image != null
              ? Image.memory(_image!, fit: BoxFit.cover)
              : Image.network(
                  _existingImage!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      const Center(child: Icon(Icons.broken_image_outlined)),
                ),
        ),
      ),
    ],
    const SizedBox(height: 20),
    _button(
      _busy
          ? 'Saving…'
          : (_editingId == null ? 'Add New Banner' : 'Save Changes'),
      _bannerActionsLocked ? null : _publish,
    ),
    if (_editingId != null)
      TextButton(
        onPressed: _bannerActionsLocked ? null : _resetForm,
        child: const Text('Cancel Edit'),
      ),
  ];

  List<Widget> _bannerList() => [
    Row(
      children: [
        const Expanded(
          child: Text(
            'Banners',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          tooltip: 'Refresh banners',
          onPressed: _bannerActionsLocked ? null : _loadBanners,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    if (_loadingBanners)
      const LinearProgressIndicator()
    else if (_listError case final error?)
      Text(error)
    else if (_banners.isEmpty)
      const Text('No banners yet.')
    else
      for (final banner in _banners) _bannerRow(banner),
  ];

  Widget _bannerRow(Map<String, dynamic> banner) {
    final id = int.tryParse(banner['id']?.toString() ?? '');
    final headline = banner['headline']?.toString().trim() ?? '';
    final subheadline = banner['subheadline']?.toString().trim() ?? '';
    final enabled = !_bannerActionsLocked && id != null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(headline, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: subheadline.isEmpty
          ? null
          : Text(subheadline, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edit banner',
            onPressed: enabled ? () => _edit(id) : null,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete banner',
            onPressed: enabled ? () => _delete(id, headline) : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: const Color(0xFFF6F7FC),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );

  Widget _button(String label, VoidCallback? onPressed) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: _blue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}
