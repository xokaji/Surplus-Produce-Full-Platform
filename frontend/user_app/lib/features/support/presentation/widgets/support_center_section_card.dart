import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/auth_session_service.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../data/support_repository.dart';

class SupportCenterSectionCard extends StatefulWidget {
  const SupportCenterSectionCard({
    super.key,
    required this.role,
    this.initialTickets,
  });

  final SupportCenterRole role;
  final List<Map<String, dynamic>>? initialTickets;

  @override
  State<SupportCenterSectionCard> createState() =>
      _SupportCenterSectionCardState();
}

class _SupportCenterSectionCardState extends State<SupportCenterSectionCard> {
  final _repository = SupportRepository();

  List<Map<String, dynamic>> _tickets = const [];
  int? _expandedFaqIndex;

  @override
  void initState() {
    super.initState();
    if (widget.initialTickets != null) {
      _tickets = widget.initialTickets!;
    } else if (AuthSessionService.currentUser != null) {
      _loadTicketSummary();
    }
  }

  Future<void> _loadTicketSummary() async {
    try {
      final list = await _repository.getMyTickets();
      if (!mounted) return;
      setState(() => _tickets = list);
    } catch (_) {
      // Silent fallback on profile cards if offline.
    }
  }

  Future<void> _openSupport({String? presetId, String view = 'create'}) async {
    final query = <String, String>{
      'role': widget.role.key,
      'view': view,
      if (presetId != null && presetId.isNotEmpty) 'preset': presetId,
    };
    final uri = Uri(path: '/support/report', queryParameters: query);
    await context.push(uri.toString());
    if (mounted) {
      _loadTicketSummary();
    }
  }

  int _activeCount() {
    int count = 0;
    for (final t in _tickets) {
      final status = _normalizedStatus(t);
      if (status != 'resolved' && status != 'closed') {
        count++;
      }
    }
    return count;
  }

  int _repliedCount() {
    int count = 0;
    for (final t in _tickets) {
      final status = _normalizedStatus(t);
      final reply = (t['adminReply'] ?? t['AdminReply'] ?? '').toString().trim();
      if (status != 'closed' &&
          (reply.isNotEmpty || status == 'waitinguser')) {
        count++;
      }
    }
    return count;
  }

  String _normalizedStatus(Map<String, dynamic> map) {
    final raw = map['status'] ?? map['Status'];
    if (raw is num) {
      switch (raw.toInt()) {
        case 0:
          return 'open';
        case 1:
          return 'inreview';
        case 2:
          return 'waitinguser';
        case 3:
          return 'resolved';
        case 4:
          return 'closed';
      }
    }
    return '${raw ?? ''}'.trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final presets = SupportRepository.presetsForRole(widget.role);
    final faqs = SupportRepository.faqsForRole(widget.role);
    final totalCount = _tickets.length;
    final activeCount = _activeCount();
    final repliedCount = _repliedCount();

    return PremiumSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: widget.role.accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  size: 22,
                  color: widget.role.accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Help & Support Center',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Quick triage & direct Admin help for ${widget.role.label}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildHeaderBadge(
                repliedCount: repliedCount,
                activeCount: activeCount,
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // Quick Issue Triage Section
          const Text(
            '1-TAP QUICK REPORT',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (int i = 0; i < presets.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _PresetQuickTile(
                    preset: presets[i],
                    accentColor: widget.role.accentColor,
                    onTap: () => _openSupport(
                      presetId: presets[i].id,
                      view: 'create',
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // Common Answers Accordion
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Text(
                    'QUICK ANSWERS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
                for (int i = 0; i < faqs.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      color: Color(0xFFE2E8F0),
                    ),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _expandedFaqIndex = _expandedFaqIndex == i ? null : i;
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.help_outline_rounded,
                                size: 15,
                                color: widget.role.accentColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  faqs[i].question,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                              ),
                              Icon(
                                _expandedFaqIndex == i
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: const Color(0xFF64748B),
                              ),
                            ],
                          ),
                          if (_expandedFaqIndex == i) ...[
                            const SizedBox(height: 6),
                            Padding(
                              padding: const EdgeInsets.only(left: 23),
                              child: Text(
                                faqs[i].answer,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Action Buttons Row
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openSupport(view: 'create'),
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.role.accentColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add_circle_outline, size: 17),
                  label: const Text(
                    'New Ticket',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openSupport(view: 'history'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F172A),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.inbox_outlined, size: 17),
                  label: Text(
                    totalCount > 0 ? 'My Tickets ($totalCount)' : 'My Tickets',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBadge({
    required int repliedCount,
    required int activeCount,
  }) {
    if (repliedCount > 0) {
      return GestureDetector(
        onTap: () => _openSupport(view: 'history'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFF6EE7B7)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF059669),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$repliedCount Reply',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF065F46),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (activeCount > 0) {
      return GestureDetector(
        onTap: () => _openSupport(view: 'history'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Text(
            '$activeCount Open',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1D4ED8),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        widget.role.label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFF475569),
        ),
      ),
    );
  }
}

class _PresetQuickTile extends StatelessWidget {
  const _PresetQuickTile({
    required this.preset,
    required this.accentColor,
    required this.onTap,
  });

  final SupportPresetOption preset;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                preset.icon,
                size: 16,
                color: accentColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              preset.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              preset.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
