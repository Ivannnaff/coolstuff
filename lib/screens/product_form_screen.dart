import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/api_exception.dart';
import '../models/thrift_item.dart';
import '../state/items_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/form_error_banner.dart';
import '../widgets/selectable_chip.dart';

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.item});

  /// Null creates a new product; otherwise the form edits this item.
  final ThriftItem? item;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<String>> _originalPriceFieldKey =
      GlobalKey<FormFieldState<String>>();
  final ScrollController _scrollController = ScrollController();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _originalPriceController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _sizeController;
  late final TextEditingController _stockController;

  late String _category;
  late String _condition;
  late double _imageAspectRatio;

  bool _submitting = false;
  String? _formError;
  Map<String, String> _serverErrors = const {};

  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _titleController = TextEditingController(text: item?.title ?? '');
    _descriptionController = TextEditingController(text: item?.description ?? '');
    _priceController = TextEditingController(text: item == null ? '' : '${item.price}');
    _originalPriceController =
        TextEditingController(text: item == null ? '' : '${item.originalPrice}');
    _imageUrlController = TextEditingController(text: item?.imageUrl ?? '');
    _sizeController = TextEditingController(text: item?.size ?? '');
    _stockController = TextEditingController(text: item == null ? '1' : '${item.stock}');
    _category = item != null && kCategories.contains(item.category)
        ? item.category
        : kCategories.first;
    _condition = item != null && kConditions.contains(item.condition) ? item.condition : 'Bagus';
    _imageAspectRatio =
        (item?.imageAspectRatio ?? 1.0).clamp(kMinAspectRatio, kMaxAspectRatio).toDouble();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _originalPriceController.dispose();
    _imageUrlController.dispose();
    _sizeController.dispose();
    _stockController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ validation

  String? _validateTitle(String? value) {
    final title = (value ?? '').trim();
    if (title.isEmpty) {
      return 'Judul barang wajib diisi';
    }
    if (title.length < 3) {
      return 'Judul minimal 3 karakter';
    }
    if (title.length > 80) {
      return 'Judul maksimal 80 karakter';
    }
    return null;
  }

  String? _validateDescription(String? value) {
    final description = (value ?? '').trim();
    if (description.isEmpty) {
      return 'Deskripsi wajib diisi';
    }
    if (description.length < 10) {
      return 'Deskripsi minimal 10 karakter';
    }
    if (description.length > 1000) {
      return 'Deskripsi maksimal 1000 karakter';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Harga thrift wajib diisi';
    }
    final price = int.tryParse(raw);
    if (price == null) {
      return 'Harga harus berupa angka';
    }
    if (price <= 0) {
      return 'Harga thrift harus lebih dari 0';
    }
    return null;
  }

  String? _validateOriginalPrice(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Harga asli wajib diisi';
    }
    final original = int.tryParse(raw);
    if (original == null) {
      return 'Harga harus berupa angka';
    }
    if (original <= 0) {
      return 'Harga asli harus lebih dari 0';
    }
    final price = int.tryParse(_priceController.text.trim());
    if (price != null && original < price) {
      return 'Harga asli tidak boleh kurang dari harga thrift';
    }
    return null;
  }

  String? _validateImageUrl(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'URL gambar wajib diisi';
    }
    if (raw.length > 500) {
      return 'URL gambar maksimal 500 karakter';
    }
    final uri = Uri.tryParse(raw);
    final valid = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    if (!valid) {
      return 'URL gambar harus diawali http:// atau https://';
    }
    return null;
  }

  String? _validateSize(String? value) {
    final size = (value ?? '').trim();
    if (size.isEmpty) {
      return 'Ukuran wajib diisi';
    }
    if (size.length > 16) {
      return 'Ukuran maksimal 16 karakter';
    }
    return null;
  }

  String? _validateStock(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) {
      return 'Stok wajib diisi';
    }
    final stock = int.tryParse(raw);
    if (stock == null) {
      return 'Stok harus berupa angka';
    }
    if (stock < 0) {
      return 'Stok tidak boleh negatif';
    }
    if (stock > 999) {
      return 'Stok maksimal 999';
    }
    return null;
  }

  // ---------------------------------------------------------------- helpers

  String? get _validPreviewUrl {
    final raw = _imageUrlController.text.trim();
    if (raw.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      return null;
    }
    return raw;
  }

  String _ratioShapeLabel(double ratio) {
    if (ratio < 0.975) {
      return 'Potret';
    }
    if (ratio > 1.025) {
      return 'Lanskap';
    }
    return 'Persegi';
  }

  void _clearServerError(String field) {
    if (_serverErrors.containsKey(field)) {
      setState(() {
        _serverErrors = Map<String, String>.of(_serverErrors)..remove(field);
      });
    }
  }

  void _onCategoryChanged(String? value) {
    if (value == null || value == _category) {
      return;
    }
    setState(() {
      _category = value;
      if (_serverErrors.containsKey('category')) {
        _serverErrors = Map<String, String>.of(_serverErrors)..remove('category');
      }
    });
  }

  void _onConditionChanged(String value) {
    if (value == _condition) {
      return;
    }
    setState(() {
      _condition = value;
      if (_serverErrors.containsKey('condition')) {
        _serverErrors = Map<String, String>.of(_serverErrors)..remove('condition');
      }
    });
  }

  void _onAspectRatioChanged(double value) {
    setState(() => _imageAspectRatio = double.parse(value.toStringAsFixed(2)));
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) {
      return;
    }
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  // ----------------------------------------------------------------- submit

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _formError = null;
      _serverErrors = const {};
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _submitting = true);

    final items = context.read<ItemsProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final editing = widget.item;
    final draft = ProductDraft(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      price: int.tryParse(_priceController.text.trim()) ?? 0,
      originalPrice: int.tryParse(_originalPriceController.text.trim()) ?? 0,
      imageUrl: _imageUrlController.text.trim(),
      imageAspectRatio: _imageAspectRatio,
      category: _category,
      condition: _condition,
      size: _sizeController.text.trim(),
      stock: int.tryParse(_stockController.text.trim()) ?? 0,
    );

    try {
      if (editing != null) {
        await items.updateProduct(editing.id, draft);
      } else {
        await items.createProduct(draft);
      }
      if (!mounted) {
        return;
      }
      navigator.pop();
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(editing != null ? 'Perubahan barang disimpan.' : 'Barang ditambahkan.')),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _serverErrors = error.fieldErrors;
        _formError = error.fieldErrors.isEmpty
            ? error.message
            : 'Periksa kembali isian yang ditandai.';
      });
      if (error.fieldErrors.isNotEmpty) {
        _formKey.currentState?.validate();
      }
      _scrollToTop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = 'Tidak bisa menyimpan barang. Periksa koneksi lalu coba lagi.';
        });
        _scrollToTop();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final conditionError = _serverErrors['condition'];

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Ubah barang' : 'Tambah barang'),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) {
              return const SizedBox.shrink();
            }
            return SingleChildScrollView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isEdit
                              ? 'Perbarui detail barang supaya pembeli dapat informasi terbaru.'
                              : 'Isi data barang dengan jujur supaya pembeli percaya.',
                          style: textTheme.bodySmall?.copyWith(fontSize: 13.5),
                        ),
                        const SizedBox(height: 18),
                        if (_formError != null) ...[
                          FormErrorBanner(message: _formError!),
                          const SizedBox(height: 16),
                        ],
                        const _SectionLabel('Foto barang'),
                        TextFormField(
                          key: const ValueKey('product-image-url'),
                          controller: _imageUrlController,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          inputFormatters: [LengthLimitingTextInputFormatter(500)],
                          onChanged: (_) {
                            _clearServerError('imageUrl');
                            setState(() {});
                          },
                          decoration: const InputDecoration(
                            labelText: 'URL gambar',
                            hintText: 'https://...',
                            prefixIcon: Icon(Icons.link_rounded, size: 20),
                            helperText:
                                'Tempel tautan foto barang. Rasio di bawah mengatur tinggi foto di beranda.',
                          ),
                          validator: (value) =>
                              _validateImageUrl(value) ?? _serverErrors['imageUrl'],
                        ),
                        const SizedBox(height: 14),
                        _buildImagePreview(),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Rasio foto',
                                style: TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.fill,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${formatAspectRatio(_imageAspectRatio)} · ${_ratioShapeLabel(_imageAspectRatio)}',
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 12,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          key: const ValueKey('product-aspect'),
                          value: _imageAspectRatio.clamp(kMinAspectRatio, kMaxAspectRatio),
                          min: kMinAspectRatio,
                          max: kMaxAspectRatio,
                          divisions: 11,
                          label: formatAspectRatio(_imageAspectRatio),
                          onChanged: _submitting ? null : _onAspectRatioChanged,
                        ),
                        const Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text('0.75 · Potret', style: _ratioHintStyle),
                            Text('1.00 · Persegi', style: _ratioHintStyle),
                            Text('1.30 · Lanskap', style: _ratioHintStyle),
                          ],
                        ),
                        const SizedBox(height: 24),
                        const _SectionLabel('Detail barang'),
                        TextFormField(
                          key: const ValueKey('product-title'),
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [LengthLimitingTextInputFormatter(80)],
                          onChanged: (_) => _clearServerError('title'),
                          decoration: const InputDecoration(
                            labelText: 'Judul barang',
                            hintText: 'Contoh: Jaket denim vintage',
                            prefixIcon: Icon(Icons.sell_outlined, size: 20),
                          ),
                          validator: (value) => _validateTitle(value) ?? _serverErrors['title'],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          key: const ValueKey('product-description'),
                          controller: _descriptionController,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 1000,
                          keyboardType: TextInputType.multiline,
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (_) => _clearServerError('description'),
                          decoration: const InputDecoration(
                            labelText: 'Deskripsi',
                            hintText: 'Kondisi barang, kelengkapan, dan alasan dijual.',
                            alignLabelWithHint: true,
                          ),
                          validator: (value) =>
                              _validateDescription(value) ?? _serverErrors['description'],
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          key: const ValueKey('product-price'),
                          controller: _priceController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(9),
                          ],
                          onChanged: (_) {
                            _clearServerError('price');
                            if (_originalPriceController.text.isNotEmpty) {
                              _originalPriceFieldKey.currentState?.validate();
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Harga thrift',
                            hintText: '550000',
                            prefixText: 'Rp ',
                            prefixIcon: Icon(Icons.payments_outlined, size: 20),
                          ),
                          validator: (value) => _validatePrice(value) ?? _serverErrors['price'],
                        ),
                        const SizedBox(height: 14),
                        // GlobalKey lets the field re-validate when the price changes.
                        TextFormField(
                          key: _originalPriceFieldKey,
                          controller: _originalPriceController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(9),
                          ],
                          onChanged: (_) => _clearServerError('originalPrice'),
                          decoration: const InputDecoration(
                            labelText: 'Harga asli',
                            hintText: '1200000',
                            prefixText: 'Rp ',
                            prefixIcon: Icon(Icons.local_offer_outlined, size: 20),
                            helperText:
                                'Harga baru sebelum diskon. Isi sama dengan harga thrift jika tanpa diskon.',
                          ),
                          validator: (value) =>
                              _validateOriginalPrice(value) ?? _serverErrors['originalPrice'],
                        ),
                        const SizedBox(height: 24),
                        const _SectionLabel('Kategori & kondisi'),
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          isExpanded: true,
                          borderRadius: BorderRadius.circular(16),
                          icon: const Icon(Icons.expand_more_rounded, color: AppColors.muted),
                          decoration: const InputDecoration(
                            labelText: 'Kategori',
                            prefixIcon: Icon(Icons.category_outlined, size: 20),
                          ),
                          items: [
                            for (final category in kCategories)
                              DropdownMenuItem<String>(
                                value: category,
                                child: Text(category),
                              ),
                          ],
                          onChanged: _submitting ? null : _onCategoryChanged,
                          validator: (value) =>
                              value == null ? 'Pilih kategori barang' : _serverErrors['category'],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Kondisi',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 13.5,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final condition in kConditions)
                              SelectableChip(
                                label: condition,
                                selected: _condition == condition,
                                onSelected: () => _onConditionChanged(condition),
                              ),
                          ],
                        ),
                        if (conditionError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            conditionError,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 12,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                              color: AppColors.danger,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey('product-size'),
                                controller: _sizeController,
                                textInputAction: TextInputAction.next,
                                inputFormatters: [LengthLimitingTextInputFormatter(16)],
                                onChanged: (_) => _clearServerError('size'),
                                decoration: const InputDecoration(
                                  labelText: 'Ukuran',
                                  hintText: 'L, 42, All Size',
                                  prefixIcon: Icon(Icons.straighten_rounded, size: 20),
                                ),
                                validator: (value) =>
                                    _validateSize(value) ?? _serverErrors['size'],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                key: const ValueKey('product-stock'),
                                controller: _stockController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(3),
                                ],
                                onChanged: (_) => _clearServerError('stock'),
                                onFieldSubmitted: (_) {
                                  if (!_submitting) {
                                    _submit();
                                  }
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Stok',
                                  hintText: '1',
                                  prefixIcon: Icon(Icons.inventory_2_outlined, size: 20),
                                ),
                                validator: (value) =>
                                    _validateStock(value) ?? _serverErrors['stock'],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        FilledButton(
                          key: const ValueKey('product-submit'),
                          onPressed: _submitting ? null : _submit,
                          child: _submitting
                              ? const ButtonLoadingIndicator()
                              : Text(_isEdit ? 'Simpan perubahan' : 'Tambah barang'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildImagePreview() {
    final url = _validPreviewUrl;
    const radius = BorderRadius.all(Radius.circular(18));

    Widget framed(Widget child) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: AspectRatio(
            aspectRatio: _imageAspectRatio.clamp(kMinAspectRatio, kMaxAspectRatio),
            child: ClipRRect(borderRadius: radius, child: child),
          ),
        ),
      );
    }

    if (url == null) {
      return framed(
        Container(
          decoration: BoxDecoration(
            color: AppColors.fill,
            borderRadius: radius,
            border: Border.all(color: AppColors.line),
          ),
          child: const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_photo_alternate_outlined, size: 30, color: AppColors.muted),
                  SizedBox(height: 8),
                  Text(
                    'Preview foto tampil di sini',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Isi URL gambar yang valid',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return framed(
      Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: AppColors.fill,
            child: Image.network(
              url,
              key: ValueKey('preview:$url:${formatAspectRatio(_imageAspectRatio)}'),
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              gaplessPlayback: true,
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded) {
                  return Opacity(opacity: 0.55, child: child);
                }
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 0.55,
                  duration: const Duration(milliseconds: 200),
                  child: child,
                );
              },
              loadingBuilder: (context, child, progress) {
                if (progress == null) {
                  return child;
                }
                return const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                return const ColoredBox(
                  color: AppColors.fill,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.image_not_supported_outlined, size: 26, color: AppColors.muted),
                        SizedBox(height: 6),
                        Text(
                          'Preview tidak tersedia',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.ink.withValues(alpha: 0.84),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Preview · ${formatAspectRatio(_imageAspectRatio)} · ${_ratioShapeLabel(_imageAspectRatio)}',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const TextStyle _ratioHintStyle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 11.5,
  height: 1.3,
  fontWeight: FontWeight.w500,
  color: AppColors.muted,
);

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 14,
          height: 1.3,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.1,
          color: AppColors.ink,
        ),
      ),
    );
  }
}
