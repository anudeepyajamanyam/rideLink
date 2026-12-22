import 'package:flutter/material.dart';
import '../../../domain/models/ride_group.dart';
import '../../../domain/models/rider.dart';
import '../../core/alongside_widgets.dart';
import '../../core/theme.dart';

class GroupDetailsSheet extends StatelessWidget {
  const GroupDetailsSheet({
    super.key,
    required this.group,
    required this.members,
    required this.onShareInvite,
    required this.onCycleSelfRole,
    required this.onLeaveGroup,
  });

  final RideGroup group;
  final List<Rider> members;
  final VoidCallback onShareInvite;
  final VoidCallback onCycleSelfRole;
  final VoidCallback onLeaveGroup;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Room ${group.code} · ${members.length} traveler${members.length == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AlongsideTheme.slate,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onShareInvite,
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: const Text('Invite'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: members.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, idx) {
                final m = members[idx];
                final stale = m.isSignalStale();
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          AlongsideTheme.avatarColorFor(m.displayName),
                      child: Text(
                        m.displayName.isNotEmpty
                            ? m.displayName[0].toUpperCase()
                            : 'R',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(
                      '${m.displayName}${m.isCurrentUser ? ' (You)' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${m.bikeName} · ${m.intercomBrand} · ${stale ? 'Stale signal' : 'Live'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: AlongsideStatusPill(
                      label: m.role.label,
                      icon: Icons.verified_user_outlined,
                      tone: m.role == RiderRole.lead
                          ? AlongsideStatusTone.brand
                          : m.role == RiderRole.sweep
                              ? AlongsideStatusTone.success
                              : AlongsideStatusTone.neutral,
                      onTap: m.isCurrentUser ? onCycleSelfRole : null,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                onLeaveGroup();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AlongsideTheme.emergencyRed,
                side: const BorderSide(color: AlongsideTheme.emergencyRed),
              ),
              icon: const Icon(Icons.exit_to_app_rounded),
              label: const Text('Leave Trip Group'),
            ),
          ),
        ],
      ),
    );
  }
}
