import 'package:flutter/material.dart';
import '../../../../data/repositories/api_ride_repository.dart';
import '../../../../data/services/deep_link_service.dart';
import '../../../../domain/models/rider.dart';
import '../../../core/theme.dart';
import '../view_models/intercom_view_model.dart';

/// Shows all rooms the rider belongs to (synced from PostgreSQL when online),
/// lets the user expand any room to see its member roster, switch active rooms,
/// share the live invite link, or leave a room.
class MyRoomsSheet extends StatefulWidget {
  const MyRoomsSheet({
    super.key,
    required this.viewModel,
    this.apiRepository,
    required this.riderName,
    required this.bikeName,
  });

  final IntercomViewModel viewModel;
  final ApiRideRepository? apiRepository;
  final String riderName;
  final String bikeName;

  @override
  State<MyRoomsSheet> createState() => _MyRoomsSheetState();
}

class _MyRoomsSheetState extends State<MyRoomsSheet> {
  bool _loading = true;
  List<Map<String, dynamic>> _rooms = const [];
  final Map<String, List<Rider>> _membersByRoom = {};
  final Set<String> _loadingMembers = {};
  String? _expandedRoomId;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    setState(() => _loading = true);
    final api = widget.apiRepository;
    if (api != null) {
      final rows = await api.fetchMyRooms();
      if (!mounted) return;
      setState(() {
        _rooms = rows;
        _loading = false;
      });
      return;
    }
    final active = widget.viewModel.group;
    setState(() {
      _rooms = active == null
          ? const []
          : [
              {
                'id': active.id,
                'room_code': active.code,
                'title': active.name,
                'member_count': widget.viewModel.members.length,
              },
            ];
      if (active != null) {
        _membersByRoom[active.id] = widget.viewModel.members;
      }
      _loading = false;
    });
  }

  Future<void> _toggleExpand(String roomId) async {
    if (_expandedRoomId == roomId) {
      setState(() => _expandedRoomId = null);
      return;
    }
    setState(() => _expandedRoomId = roomId);
    if (_membersByRoom.containsKey(roomId)) return;

    final api = widget.apiRepository;
    if (api == null) return;
    setState(() => _loadingMembers.add(roomId));
    final members = await api.fetchRoomMembers(roomId);
    if (!mounted) return;
    setState(() {
      _membersByRoom[roomId] = members;
      _loadingMembers.remove(roomId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final subtleText =
        isDark ? const Color(0xFFB5B0A6) : AlongsideTheme.slate;
    final activeId = widget.viewModel.group?.id;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'My Rooms',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh rooms',
                  onPressed: _loadRooms,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_rooms.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    Icon(Icons.groups_2_outlined, size: 40, color: subtleText),
                    const SizedBox(height: 10),
                    Text(
                      widget.apiRepository == null
                          ? 'No active room yet. Create or join a room to see members.'
                          : 'You haven’t joined any rooms yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: subtleText),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _rooms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = _rooms[index];
                    final id = r['id']?.toString() ?? '';
                    final code = r['room_code']?.toString() ?? '';
                    final title = r['title']?.toString() ?? 'Ride Room';
                    final count = (r['member_count'] as num?)?.toInt() ?? 1;
                    final isActive = id == activeId;
                    final isExpanded = id == _expandedRoomId;
                    final members = _membersByRoom[id];
                    final loadingMembers = _loadingMembers.contains(id);

                    return Container(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isActive
                              ? const Color(0xFF15803D)
                              : (isDark
                                  ? AlongsideTheme.hairlineDark
                                  : AlongsideTheme.hairlineLight),
                          width: isActive ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            onTap: () => _toggleExpand(id),
                            leading: CircleAvatar(
                              backgroundColor: isActive
                                  ? const Color(0xFF15803D)
                                  : AlongsideTheme.brandOrange,
                              child: const Icon(
                                Icons.headset_mic_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              title,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              'Code: $code · $count member${count == 1 ? '' : 's'}',
                              style: TextStyle(color: subtleText, fontSize: 12.5),
                            ),
                            trailing: Icon(
                              isExpanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                            ),
                          ),
                          if (isExpanded)
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Divider(height: 1),
                                  const SizedBox(height: 10),
                                  if (loadingMembers)
                                    const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(8),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (members == null || members.isEmpty)
                                    Text(
                                      'No member details available.',
                                      style: TextStyle(
                                        color: subtleText,
                                        fontSize: 12.5,
                                      ),
                                    )
                                  else
                                    ...members.map(
                                      (m) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.person_outline_rounded,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                m.displayName +
                                                    (m.isCurrentUser
                                                        ? ' (You)'
                                                        : ''),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? Colors.white12
                                                    : Colors.black
                                                        .withValues(alpha: 0.06),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                m.role.label,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: subtleText,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      if (!isActive)
                                        FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 48),
                                          ),
                                          onPressed: () async {
                                            final nav = Navigator.of(context);
                                            await widget.viewModel
                                                .joinRideByCode(
                                              code: code,
                                              riderName: widget.riderName,
                                              bikeName: widget.bikeName,
                                            );
                                            if (mounted) nav.pop();
                                          },
                                          icon: const Icon(Icons.login_rounded,
                                              size: 18),
                                          label: const Text('Switch'),
                                        ),
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 48),
                                        ),
                                        onPressed: () {
                                          final inviteBase = widget.apiRepository?.apiBaseUrl ??
                                              'https://alongside-api-6n6b.onrender.com';
                                          AppLinksDeepLinkService(
                                            inviteBaseUrl: inviteBase,
                                          ).shareRideInvite(
                                            rideName: title,
                                            roomCode: code,
                                          );
                                        },
                                        icon: const Icon(Icons.share_rounded,
                                            size: 18),
                                        label: const Text('Share Link'),
                                      ),
                                      if (widget.apiRepository != null)
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(0, 48),
                                            foregroundColor:
                                                const Color(0xFFB91C1C),
                                          ),
                                          onPressed: () async {
                                            await widget.apiRepository!
                                                .leaveRoom(id);
                                            await _loadRooms();
                                          },
                                          icon: const Icon(
                                              Icons.logout_rounded,
                                              size: 18),
                                          label: const Text('Leave'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
