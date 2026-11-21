// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/ui/app_spacing.dart';
import '../data/support_repository.dart';

enum _SupportTab { create, history }

class SupportReportPage extends StatefulWidget {
  const SupportReportPage({
    super.key,
    this.initialRole,
    this.initialPresetId,
    this.initialView,
    this.initialOrderId,
  });

  final String? initialRole;
  final String? initialPresetId;
  final String? initialView;
  final String? initialOrderId;

  @override
  State<SupportReportPage> createState() => _SupportReportPageState();
}

class _SupportReportPageState extends State<SupportReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _repository = SupportRepository();
  final _uploadService = BackendImageUploadService();
  final _imagePicker = ImagePicker();

  bool _submitting = false;
  bool _loadingTickets = true;
  bool _loadingContext = true;
  bool _uploadingAttachment = false;
  final Set<String> _closingTicketIds = <String>{};

  List<Map<String, dynamic>> _tickets = const [];
  SupportCenterRole _activeRole = SupportCenterRole.buyer;
  SupportRoleContextData? _roleContext;

  String? _selectedOrderId;
  String? _attachmentUrl;
  String? _attachmentName;

  int _category = 1; // Order Issue
  int _priority = 1; // Medium
  _SupportTab _activeTab = _SupportTab.create;

  static const List<_DropdownOption> _categories = [
    _DropdownOption(
      value: 1,
      label: 'Order Issue',
      icon: Icons.receipt_long_outlined,
    ),
    _DropdownOption(
      value: 2,
      label: 'Payment',
      icon: Icons.payments_outlined,
    ),
    _DropdownOption(
      value: 4,
      label: 'Account / KYC',
      icon: Icons.manage_accounts_outlined,
    ),
    _DropdownOption(
      value: 0,
      label: 'Bug / AI',
      icon: Icons.bug_report_outlined,
    ),
    _DropdownOption(
      value: 3,
      label: 'Abuse Report',
      icon: Icons.report_problem_outlined,
    ),
    _DropdownOption(
      value: 5,
      label: 'Feature Idea',
      icon: Icons.lightbulb_outline,
    ),
  ];

  static const List<_DropdownOption> _priorities = [
    _DropdownOption(
      value: 0,
      label: 'Low',
      icon: Icons.low_priority_rounded,
    ),
    _DropdownOption(
      value: 1,
      label: 'Medium',
      icon: Icons.flag_outlined,
    ),
    _DropdownOption(
      value: 2,
      label: 'High',
      icon: Icons.priority_high_rounded,
    ),
    _DropdownOption(
      value: 3,
      label: 'Urgent',
      icon: Icons.error_outline_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialRole != null && widget.initialRole!.trim().isNotEmpty) {
      _activeRole = SupportCenterRole.fromRaw(widget.initialRole);
    }
    if ((widget.initialView ?? '').trim().toLowerCase() == 'history') {
      _activeTab = _SupportTab.history;
    }
    if (SupportRepository.isValidUuid(widget.initialOrderId)) {
      _selectedOrderId = widget.initialOrderId!.trim();
    }
    _loadAll();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadTickets(),
      _loadContext(
        preferredRole:
            (widget.initialRole != null && widget.initialRole!.trim().isNotEmpty)
                ? _activeRole
                : null,
      ),
    ]);
  }

  Future<void> _loadContext({SupportCenterRole? preferredRole}) async {
    setState(() => _loadingContext = true);
    try {
      final ctx = await _repository.loadRoleContext(
        preferredRole: preferredRole,
      );
      if (!mounted) return;
      setState(() {
        _roleContext = ctx;
        _activeRole = ctx.activeRole;
      });
    } finally {
      if (mounted) setState(() => _loadingContext = false);
    }
  }

  Future<void> _loadTickets() async {
    setState(() => _loadingTickets = true);
    try {
      final tickets = await _repository.getMyTickets();
      if (!mounted) return;
      setState(() => _tickets = tickets);
    } catch (_) {
      if (!mounted) return;
      setState(() => _tickets = const []);
    } finally {
      if (mounted) setState(() => _loadingTickets = false);
    }
  }

  Future<void> _pickAndUploadAttachment(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 84,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;

      setState(() => _uploadingAttachment = true);
      final uploadedUrl = await _uploadService.uploadSupportAttachment(
        file: picked,
      );
      if (!mounted) return;
      setState(() {
        _attachmentUrl = uploadedUrl;
        _attachmentName = picked.name.isEmpty ? 'attachment.webp' : picked.name;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo attached.')),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Could not upload photo. Max size is 2 MB.',
      );
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _uploadingAttachment = false);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      final ctx = _roleContext;
      final relatedStoreId =
          _activeRole == SupportCenterRole.seller ? ctx?.storeId : null;
      final relatedDriverId =
          _activeRole == SupportCenterRole.driver ? ctx?.driverProfileId : null;

      await _repository.createTicket(
        category: _category,
        priority: _priority,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        attachmentUrl: _attachmentUrl,
        relatedOrderId: _selectedOrderId,
        relatedStoreId: relatedStoreId,
        relatedDriverProfileId: relatedDriverId,
      );
      if (!mounted) return;
      _titleController.clear();
      _descriptionController.clear();
      setState(() {
        _selectedOrderId = null;
        _attachmentUrl = null;
        _attachmentName = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support ticket submitted.')),
      );
      await _loadTickets();
      if (mounted) {
        setState(() => _activeTab = _SupportTab.history);
      }
    } catch (e) {
      if (!mounted) return;
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Failed to submit support ticket.',
      );
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmAndCloseTicket(Map<String, dynamic> ticket) async {
    final ticketId = _readString(ticket, const ['id', 'Id']);
    if (!SupportRepository.isValidUuid(ticketId)) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close Support Ticket?'),
        content: const Text(
          'Mark this support ticket as resolved and close it?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1F7A4D),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Close Ticket'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _closingTicketIds.add(ticketId));
    try {
      await _repository.closeTicket(ticketId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket closed.')),
      );
      await _loadTickets();
    } catch (e) {
      if (!mounted) return;
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Could not close support ticket.',
      );
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _closingTicketIds.remove(ticketId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Help & Support',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        actions: [
          IconButton(
            onPressed: _loadingTickets ? null : _loadAll,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF1F7A4D)),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFF1F7A4D),
          onRefresh: _loadAll,
          child: ListView(
            padding: pagePadding(context),
            children: [
              // Primary 2-Tab Switcher: New Ticket | My Tickets
              _buildTabSwitcher(),
              const SizedBox(height: AppSpacing.md),
              if (_activeTab == _SupportTab.create)
                _buildNewTicketSection()
              else
                _buildMyTicketsSection(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabSwitcher() {
    final myTicketsLabel = _tickets.isEmpty
        ? 'My Tickets'
        : 'My Tickets (${_tickets.length})';

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabPill(
              icon: Icons.add_circle_outline_rounded,
              label: 'New Ticket',
              selected: _activeTab == _SupportTab.create,
              onTap: () => setState(() => _activeTab = _SupportTab.create),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabPill(
              icon: Icons.inbox_outlined,
              label: myTicketsLabel,
              selected: _activeTab == _SupportTab.history,
              onTap: () => setState(() => _activeTab = _SupportTab.history),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewTicketSection() {
    final orders = _roleContext?.orders ?? const <SupportOrderContextItem>[];
    final validSelectedOrder = orders.any((o) => o.id == _selectedOrderId)
        ? _selectedOrderId
        : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF6EE),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.support_agent_outlined,
                    size: 18,
                    color: Color(0xFF1F7A4D),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'New Ticket',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. Issue Category Dropdown
            DropdownButtonFormField<int>(
              initialValue: _category,
              decoration: InputDecoration(
                labelText: 'Issue Category',
                prefixIcon: const Icon(Icons.category_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: _categories
                  .map(
                    (c) => DropdownMenuItem<int>(
                      value: c.value,
                      child: Text(c.label),
                    ),
                  )
                  .toList(),
              onChanged: _submitting
                  ? null
                  : (v) {
                      if (v != null) setState(() => _category = v);
                    },
            ),
            const SizedBox(height: 12),

            // 2. Priority Dropdown
            DropdownButtonFormField<int>(
              initialValue: _priority,
              decoration: InputDecoration(
                labelText: 'Priority',
                prefixIcon: const Icon(Icons.flag_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: _priorities
                  .map(
                    (p) => DropdownMenuItem<int>(
                      value: p.value,
                      child: Text(p.label),
                    ),
                  )
                  .toList(),
              onChanged: _submitting
                  ? null
                  : (v) {
                      if (v != null) setState(() => _priority = v);
                    },
            ),
            const SizedBox(height: 12),

            // 3. Related Order Dropdown (Optional)
            if (!_loadingContext && orders.isNotEmpty) ...[
              DropdownButtonFormField<String?>(
                initialValue: validSelectedOrder,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Related Order (Optional)',
                  prefixIcon: const Icon(Icons.receipt_long_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text(
                      'None (General Inquiry)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ...orders.map(
                    (o) => DropdownMenuItem<String?>(
                      value: o.id,
                      child: Text(
                        o.summary,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: _submitting
                    ? null
                    : (v) => setState(() => _selectedOrderId = v),
              ),
              const SizedBox(height: 12),
            ],

            // 4. Subject Field
            TextFormField(
              controller: _titleController,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: 'Subject',
                hintText: 'Brief summary of your issue',
                prefixIcon: const Icon(Icons.short_text_rounded),
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Enter a subject';
                if (text.length < 5) return 'Use at least 5 characters';
                return null;
              },
            ),
            const SizedBox(height: 12),

            // 5. Description Field
            TextFormField(
              controller: _descriptionController,
              maxLines: 4,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: 'Description',
                hintText: 'Describe your issue...',
                prefixIcon: const Icon(Icons.notes_rounded),
                counterText: '',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Enter a description';
                if (text.length < 10) return 'Use at least 10 characters';
                return null;
              },
            ),
            const SizedBox(height: 12),

            // 6. Optional Attachment
            _buildAttachmentControl(),
            const SizedBox(height: 16),

            // 7. Submit CTA
            FilledButton.icon(
              onPressed: (_submitting || _uploadingAttachment) ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A4D),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_outlined, size: 18),
              label: Text(
                _submitting ? 'Submitting...' : 'Submit Ticket',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentControl() {
    final hasAttachment =
        _attachmentUrl != null && _attachmentUrl!.trim().isNotEmpty;

    if (_uploadingAttachment) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF1F7A4D),
              ),
            ),
            SizedBox(width: 10),
            Text(
              'Uploading attachment...',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ],
        ),
      );
    }

    if (hasAttachment) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF6EE),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFB7E4C7)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                _attachmentUrl!,
                width: 42,
                height: 42,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  width: 42,
                  height: 42,
                  color: const Color(0xFFDDF4E6),
                  child: const Icon(
                    Icons.image_outlined,
                    color: Color(0xFF1F7A4D),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _attachmentName ?? 'Attached photo',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF14532D),
                ),
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() {
                  _attachmentUrl = null;
                  _attachmentName = null;
                });
              },
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFB91C1C),
                size: 20,
              ),
              tooltip: 'Remove attachment',
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickAndUploadAttachment(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined, size: 17),
            label: const Text('Choose Photo'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1F7A4D),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              minimumSize: const Size.fromHeight(42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickAndUploadAttachment(ImageSource.camera),
            icon: const Icon(Icons.photo_camera_outlined, size: 17),
            label: const Text('Take Photo'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1F7A4D),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              minimumSize: const Size.fromHeight(42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMyTicketsSection() {
    if (_loadingTickets) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: Color(0xFF1F7A4D)),
        ),
      );
    }

    if (_tickets.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF6EE),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.inbox_outlined,
                color: Color(0xFF1F7A4D),
                size: 22,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'No Support Tickets Yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tickets you submit will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _tickets
          .map(
            (ticket) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildTicketCard(ticket),
            ),
          )
          .toList(),
    );
  }

  Widget _buildTicketCard(Map<String, dynamic> ticket) {
    final ticketId = _readString(ticket, const ['id', 'Id']);
    final title = _readString(ticket, const ['title', 'Title']);
    final description = _readString(
      ticket,
      const ['description', 'Description'],
    );
    final categoryLabel = _formatCategory(ticket['category'] ?? ticket['Category']);
    final priorityLabel = _formatPriority(ticket['priority'] ?? ticket['Priority']);
    final statusInfo = _readStatus(ticket);
    final createdAt = _formatDate(
      _readString(ticket, const ['createdAt', 'CreatedAt']),
    );
    final adminReply = _readString(ticket, const ['adminReply', 'AdminReply']);
    final attachmentUrl = BackendImageUploadService.resolveMediaUrl(
      _readString(ticket, const ['attachmentUrl', 'AttachmentUrl']),
    );
    final relatedOrderId = _readString(
      ticket,
      const ['relatedOrderId', 'RelatedOrderId'],
    );
    final isClosing = _closingTicketIds.contains(ticketId);
    final canClose =
        statusInfo.code != 'resolved' &&
        statusInfo.code != 'closed' &&
        SupportRepository.isValidUuid(ticketId);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title.isEmpty ? 'Support Ticket' : title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusInfo.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusInfo.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: statusInfo.color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _TagPill(label: categoryLabel),
              _TagPill(label: 'Priority: $priorityLabel'),
              if (relatedOrderId.isNotEmpty)
                _TagPill(label: 'Order ${_shortOrderCode(relatedOrderId)}'),
              if (createdAt.isNotEmpty) _TagPill(label: createdAt),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF334155),
                height: 1.4,
              ),
            ),
          ],
          if (attachmentUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                attachmentUrl,
                height: 110,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          if (adminReply.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6EE),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFB7E4C7)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 14,
                        color: Color(0xFF1F7A4D),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Admin Reply',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF14532D),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    adminReply,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF166534),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (canClose) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: isClosing ? null : () => _confirmAndCloseTicket(ticket),
                icon: isClosing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 16),
                label: const Text('Mark as Resolved & Close'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1F7A4D),
                  side: const BorderSide(color: Color(0xFFB7E4C7)),
                  backgroundColor: const Color(0xFFF6FAF7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _readString(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final v = map[key];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (clean.isEmpty) return '#A0000';
    final tail = clean.length >= 4 ? clean.substring(clean.length - 4) : clean;
    return '#A${tail.padLeft(4, '0')}';
  }

  String _formatCategory(dynamic raw) {
    if (raw is num) {
      for (final c in _categories) {
        if (c.value == raw.toInt()) return c.label;
      }
    }
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty) return 'General';
    final parsed = int.tryParse(text);
    if (parsed != null) {
      for (final c in _categories) {
        if (c.value == parsed) return c.label;
      }
    }
    return text;
  }

  String _formatPriority(dynamic raw) {
    if (raw is num) {
      for (final p in _priorities) {
        if (p.value == raw.toInt()) return p.label;
      }
    }
    final text = '${raw ?? ''}'.trim();
    if (text.isEmpty) return 'Medium';
    final parsed = int.tryParse(text);
    if (parsed != null) {
      for (final p in _priorities) {
        if (p.value == parsed) return p.label;
      }
    }
    return text;
  }

  _StatusMeta _readStatus(Map<String, dynamic> ticket) {
    final raw = ticket['status'] ?? ticket['Status'];
    final adminReply = _readString(ticket, const ['adminReply', 'AdminReply']);
    String code = '';
    if (raw is num) {
      switch (raw.toInt()) {
        case 0:
          code = 'open';
          break;
        case 1:
          code = 'inreview';
          break;
        case 2:
          code = 'waitinguser';
          break;
        case 3:
          code = 'resolved';
          break;
        case 4:
          code = 'closed';
          break;
      }
    } else {
      code = '${raw ?? ''}'.trim().toLowerCase();
    }

    if (code == 'resolved') {
      return const _StatusMeta('resolved', 'Resolved', Color(0xFF15803D));
    }
    if (code == 'closed') {
      return const _StatusMeta('closed', 'Closed', Color(0xFF475569));
    }
    if (adminReply.isNotEmpty || code == 'waitinguser') {
      return const _StatusMeta(
        'waitinguser',
        'Admin Replied',
        Color(0xFF1F7A4D),
      );
    }
    if (code == 'inreview') {
      return const _StatusMeta('inreview', 'In Review', Color(0xFF0284C7));
    }
    return const _StatusMeta('open', 'Open', Color(0xFF2563EB));
  }

  String _formatDate(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }
}

class _DropdownOption {
  const _DropdownOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final int value;
  final String label;
  final IconData icon;
}

class _StatusMeta {
  const _StatusMeta(this.code, this.label, this.color);

  final String code;
  final String label;
  final Color color;
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x140F172A),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected
                  ? const Color(0xFF1F7A4D)
                  : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected
                    ? const Color(0xFF1F7A4D)
                    : const Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF475569),
        ),
      ),
    );
  }
}
