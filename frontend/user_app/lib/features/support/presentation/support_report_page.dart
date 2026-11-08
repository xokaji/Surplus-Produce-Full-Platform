import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_error_formatter.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../data/support_repository.dart';

enum _SupportView { create, history }

class SupportReportPage extends StatefulWidget {
  const SupportReportPage({super.key});

  @override
  State<SupportReportPage> createState() => _SupportReportPageState();
}

class _SupportReportPageState extends State<SupportReportPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _repository = SupportRepository();

  bool _submitting = false;
  bool _loadingTickets = true;
  List<Map<String, dynamic>> _tickets = const [];
  int _category = 1;
  int _priority = 1;
  _SupportView? _view = _SupportView.create;

  static const List<_CategoryOption> _categories = [
    _CategoryOption(value: 0, label: 'Bug', icon: Icons.bug_report_outlined),
    _CategoryOption(
      value: 1,
      label: 'Order Issue',
      icon: Icons.receipt_long_outlined,
    ),
    _CategoryOption(value: 2, label: 'Payment', icon: Icons.payments_outlined),
    _CategoryOption(
      value: 3,
      label: 'Abuse Report',
      icon: Icons.report_problem_outlined,
    ),
    _CategoryOption(
      value: 4,
      label: 'Account',
      icon: Icons.manage_accounts_outlined,
    ),
    _CategoryOption(value: 5, label: 'Feature', icon: Icons.lightbulb_outline),
  ];

  static const List<_PriorityOption> _priorities = [
    _PriorityOption(value: 0, label: 'Low', color: Color(0xFF0EA5E9)),
    _PriorityOption(value: 1, label: 'Medium', color: Color(0xFF2563EB)),
    _PriorityOption(value: 2, label: 'High', color: Color(0xFFF59E0B)),
    _PriorityOption(value: 3, label: 'Urgent', color: Color(0xFFDC2626)),
  ];

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await _repository.createTicket(
        category: _category,
        priority: _priority,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
      );
      if (!mounted) return;
      _titleController.clear();
      _descriptionController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support ticket submitted successfully.')),
      );
      await _loadTickets();
      if (mounted) {
        setState(() => _view = _SupportView.history);
      }
    } catch (e) {
      if (!mounted) return;
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Failed to submit support ticket.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentView = _view ?? _SupportView.create;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F5F3),
      appBar: AppBar(
        title: const Text('Support Center'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadTickets,
          child: ListView(
            padding: pagePadding(context),
            children: [
              _buildSupportHeaderCard(currentView),
              const SizedBox(height: AppSpacing.md),
              if (currentView == _SupportView.create) _buildCreateView(),
              if (currentView == _SupportView.history) _buildHistoryView(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupportHeaderCard(_SupportView currentView) {
    return PremiumSurfaceCard(
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
            colors: [Color(0xFFE6F4EA), Color(0xFFEFF6FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      color: Color(0xFF166534),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need help?',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Raise issues or feedback and get direct support from the admin team.',
                          style: TextStyle(
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<_SupportView>(
                segments: const [
                  ButtonSegment(
                    value: _SupportView.create,
                    icon: Icon(Icons.add_circle_outline),
                    label: Text('New Ticket'),
                  ),
                  ButtonSegment(
                    value: _SupportView.history,
                    icon: Icon(Icons.history),
                    label: Text('My Tickets'),
                  ),
                ],
                selected: {currentView},
                onSelectionChanged: (value) {
                  final nextView = value.isEmpty
                      ? _SupportView.create
                      : value.first;
                  setState(() => _view = nextView);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCreateView() {
    final selectedCategory = _categories.firstWhere(
      (c) => c.value == _category,
      orElse: () => _categories.first,
    );
    final selectedPriority = _priorities.firstWhere(
      (p) => p.value == _priority,
      orElse: () => _priorities[1],
    );

    return PremiumSurfaceCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PremiumSectionTitle(
              title: 'Create Ticket',
              subtitle: 'Share enough detail so admin can resolve faster.',
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Category',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            _selectField(
              label: selectedCategory.label,
              leading: Icon(
                selectedCategory.icon,
                size: 18,
                color: const Color(0xFF0F766E),
              ),
              onTap: _pickCategory,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Priority',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            _selectField(
              label: selectedPriority.label,
              leading: Icon(
                Icons.flag_outlined,
                size: 18,
                color: selectedPriority.color,
              ),
              trailing: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: selectedPriority.color,
                  shape: BoxShape.circle,
                ),
              ),
              onTap: _pickPriority,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Ex: Order not delivered / Payment failed',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Title is required';
                if (text.length < 5) return 'Use at least 5 characters';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _descriptionController,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'Description',
                hintText:
                    'Explain what happened, when it happened, and expected result.',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.isEmpty) return 'Description is required';
                if (text.length < 10) return 'Use at least 10 characters';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            PremiumPrimaryButton(
              label: _submitting ? 'Submitting...' : 'Submit Ticket',
              leading: const Icon(Icons.send_outlined, size: 18),
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _selectField({
    required String label,
    required Widget leading,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD1D5DB)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            if (trailing != null) ...[trailing, const SizedBox(width: 8)],
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF64748B),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCategory() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: _categories.map((option) {
              final isSelected = option.value == _category;
              return ListTile(
                leading: Icon(
                  option.icon,
                  color: isSelected ? const Color(0xFF0F766E) : null,
                ),
                title: Text(option.label),
                trailing: isSelected
                    ? const Icon(Icons.check_circle, color: Color(0xFF0F766E))
                    : null,
                onTap: () => Navigator.of(context).pop(option.value),
              );
            }).toList(),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    setState(() => _category = selected);
  }

  Future<void> _pickPriority() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: _priorities.map((option) {
              final isSelected = option.value == _priority;
              return ListTile(
                leading: Icon(Icons.flag_outlined, color: option.color),
                title: Text(option.label),
                trailing: isSelected
                    ? Icon(Icons.check_circle, color: option.color)
                    : null,
                onTap: () => Navigator.of(context).pop(option.value),
              );
            }).toList(),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    setState(() => _priority = selected);
  }

  Widget _buildHistoryView() {
    return PremiumSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PremiumSectionTitle(
            title: 'My Tickets',
            subtitle: '${_tickets.length} ticket(s)',
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_loadingTickets)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_tickets.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Text(
                'No support tickets yet. Create one if you need help.',
                style: TextStyle(color: Color(0xFF475569)),
              ),
            )
          else
            ..._tickets.map(_ticketCard),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.bottomRight,
            child: IconButton.filledTonal(
              onPressed: _loadingTickets ? null : _loadTickets,
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh tickets',
            ),
          ),
        ],
      ),
    );
  }

  Widget _ticketCard(Map<String, dynamic> ticket) {
    final title = _readString(ticket, const ['title']);
    final description = _readString(ticket, const ['description']);
    final adminReply = _readString(ticket, const ['adminReply']);
    final createdAt = _formatDate(_readString(ticket, const ['createdAt']));
    final status = _readStatus(ticket);
    final priority = _readPriority(ticket);
    final category = _readCategory(ticket);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title.isEmpty ? 'Untitled Ticket' : title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _statusChip(status),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _metaChip(
                Icons.label_outline,
                category.label,
                const Color(0xFF475569),
              ),
              _metaChip(Icons.priority_high, priority.label, priority.color),
              if (createdAt.isNotEmpty)
                _metaChip(Icons.schedule, createdAt, const Color(0xFF64748B)),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(description, style: const TextStyle(color: Color(0xFF334155))),
          ],
          if (adminReply.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF3),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFA7F3D0)),
              ),
              child: Text(
                'Admin reply: $adminReply',
                style: const TextStyle(
                  color: Color(0xFF065F46),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusChip(_StatusMeta status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: status.color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _metaChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _readString(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final exact = map[key];
      if (exact != null && exact.toString().trim().isNotEmpty) {
        return exact.toString().trim();
      }
      final found = map.keys.firstWhere(
        (k) => k.toLowerCase() == key.toLowerCase(),
        orElse: () => '',
      );
      if (found.isNotEmpty) {
        final value = map[found];
        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }
    }
    return '';
  }

  String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final local = parsed.toLocal();
    final date =
        '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }

  _StatusMeta _readStatus(Map<String, dynamic> map) {
    final raw = map['status'] ?? map['Status'];
    final asInt = raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}');
    if (asInt == 0) {
      return const _StatusMeta(label: 'Open', color: Color(0xFFF59E0B));
    }
    if (asInt == 1) {
      return const _StatusMeta(label: 'In Review', color: Color(0xFF2563EB));
    }
    if (asInt == 2) {
      return const _StatusMeta(label: 'Waiting User', color: Color(0xFF7C3AED));
    }
    if (asInt == 3) {
      return const _StatusMeta(label: 'Resolved', color: Color(0xFF059669));
    }
    if (asInt == 4) {
      return const _StatusMeta(label: 'Closed', color: Color(0xFF475569));
    }
    final text = '${raw ?? ''}'.trim().toLowerCase();
    if (text == 'open') {
      return const _StatusMeta(label: 'Open', color: Color(0xFFF59E0B));
    }
    if (text == 'inreview') {
      return const _StatusMeta(label: 'In Review', color: Color(0xFF2563EB));
    }
    if (text == 'waitinguser') {
      return const _StatusMeta(label: 'Waiting User', color: Color(0xFF7C3AED));
    }
    if (text == 'resolved') {
      return const _StatusMeta(label: 'Resolved', color: Color(0xFF059669));
    }
    if (text == 'closed') {
      return const _StatusMeta(label: 'Closed', color: Color(0xFF475569));
    }
    return const _StatusMeta(label: 'Unknown', color: Color(0xFF475569));
  }

  _PriorityMeta _readPriority(Map<String, dynamic> map) {
    final raw = map['priority'] ?? map['Priority'];
    final asInt = raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}');
    if (asInt == 0) {
      return const _PriorityMeta(label: 'Low', color: Color(0xFF0EA5E9));
    }
    if (asInt == 1) {
      return const _PriorityMeta(label: 'Medium', color: Color(0xFF2563EB));
    }
    if (asInt == 2) {
      return const _PriorityMeta(label: 'High', color: Color(0xFFF59E0B));
    }
    if (asInt == 3) {
      return const _PriorityMeta(label: 'Urgent', color: Color(0xFFDC2626));
    }
    final text = '${raw ?? ''}'.trim().toLowerCase();
    if (text == 'low') {
      return const _PriorityMeta(label: 'Low', color: Color(0xFF0EA5E9));
    }
    if (text == 'medium') {
      return const _PriorityMeta(label: 'Medium', color: Color(0xFF2563EB));
    }
    if (text == 'high') {
      return const _PriorityMeta(label: 'High', color: Color(0xFFF59E0B));
    }
    if (text == 'urgent') {
      return const _PriorityMeta(label: 'Urgent', color: Color(0xFFDC2626));
    }
    return const _PriorityMeta(label: 'Unknown', color: Color(0xFF475569));
  }

  _CategoryMeta _readCategory(Map<String, dynamic> map) {
    final raw = map['category'] ?? map['Category'];
    final asInt = raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}');
    if (asInt == 0) return const _CategoryMeta(label: 'Bug');
    if (asInt == 1) return const _CategoryMeta(label: 'Order Issue');
    if (asInt == 2) return const _CategoryMeta(label: 'Payment');
    if (asInt == 3) return const _CategoryMeta(label: 'Abuse Report');
    if (asInt == 4) return const _CategoryMeta(label: 'Account');
    if (asInt == 5) return const _CategoryMeta(label: 'Feature');

    final text = '${raw ?? ''}'.trim().toLowerCase();
    if (text == 'bug') return const _CategoryMeta(label: 'Bug');
    if (text == 'orderissue') return const _CategoryMeta(label: 'Order Issue');
    if (text == 'paymentissue') return const _CategoryMeta(label: 'Payment');
    if (text == 'abusereport') {
      return const _CategoryMeta(label: 'Abuse Report');
    }
    if (text == 'accountissue') return const _CategoryMeta(label: 'Account');
    if (text == 'featurerequest') return const _CategoryMeta(label: 'Feature');
    return const _CategoryMeta(label: 'General');
  }
}

class _CategoryOption {
  const _CategoryOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final int value;
  final String label;
  final IconData icon;
}

class _PriorityOption {
  const _PriorityOption({
    required this.value,
    required this.label,
    required this.color,
  });

  final int value;
  final String label;
  final Color color;
}

class _StatusMeta {
  const _StatusMeta({required this.label, required this.color});

  final String label;
  final Color color;
}

class _PriorityMeta {
  const _PriorityMeta({required this.label, required this.color});

  final String label;
  final Color color;
}

class _CategoryMeta {
  const _CategoryMeta({required this.label});

  final String label;
}
