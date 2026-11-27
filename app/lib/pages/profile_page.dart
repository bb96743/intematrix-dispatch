import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/session.dart';
import '../core/system.dart';
import 'change_password_sheet.dart';
import 'income_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _version = '—';

  @override
  void initState() {
    super.initState();
    // 版本号取自 APK 本身（versionName + versionCode），交付时可直接核对安装包
    SystemBridge.appVersion().then((v) {
      if (mounted) {
        setState(() => _version = v);
      }
    });
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('退出后需要重新输入工号和密码。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await Session.logout();
    }
  }

  Future<void> _changePassword() async {
    final ok = await showChangePasswordSheet(context);
    if (ok != true || !mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('密码已修改'),
        content: const Text('当前登录已失效，请用新密码重新登录。'),
        actions: [
          FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('去登录')),
        ],
      ),
    );
    await Session.logout();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = Session.realName.isEmpty ? Session.username : Session.realName;
    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: scheme.primary,
                    child: Text(
                      name.isEmpty ? '师' : name.characters.first,
                      style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (Session.techNo.isNotEmpty) '工号 ${Session.techNo}',
                            if (Session.city.isNotEmpty) '${Session.city}${Session.district}',
                          ].join(' · '),
                          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _stat(
                  context,
                  icon: Icons.star_outline,
                  label: '服务评分',
                  value: Session.score.isEmpty ? '—' : Session.score,
                  color: const Color(0xFFD46B08),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  context,
                  icon: Icons.assignment_outlined,
                  label: '在手工单',
                  value: '${Session.currentOrders}',
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const _SectionLabel('收入与结算'),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.savings_outlined, size: 20, color: scheme.primary),
              title: const Text('我的收入', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text(
                '按月查看结算单、逐单提成与申诉进度',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const IncomePage()),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('账号安全'),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.lock_outline, size: 20, color: scheme.primary),
              title: const Text('修改密码', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              subtitle: Text(
                '改完当前登录失效，需用新密码重新登录',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              trailing: const Icon(Icons.chevron_right, size: 18),
              onTap: _changePassword,
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('连接信息'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                _infoRow(context, Icons.dns_outlined, '服务地址', Api.baseUrl),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _infoRow(context, Icons.person_outline, '登录账号', Session.username),
                const Divider(height: 1, indent: 16, endIndent: 16),
                _infoRow(
                  context,
                  Icons.verified_user_outlined,
                  '数据权限',
                  '仅能操作本人名下的工单与配件单据',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _SectionLabel('关于'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('上门维修派工系统 · 师傅端', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('版本 $_version', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(
                    '领用 → 核销 → 退库三单闭环，材料费自动归集到工单。所有提交均需客服审核，审核通过才动库存。',
                    style: TextStyle(fontSize: 12.5, height: 1.55, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: () => _logout(context),
              icon: Icon(Icons.logout, size: 18, color: scheme.error),
              label: Text('退出登录', style: TextStyle(color: scheme.error)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: scheme.error.withValues(alpha: 0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontSize: 13.5)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
