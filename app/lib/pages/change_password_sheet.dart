import 'package:material_ui/material_ui.dart';

import '../core/api.dart';

/// 修改密码：后台账号与师傅账号共用 `/api/auth/password`。
///
/// 改完当前 token 立即失效，调用方需要引导用户重新登录。
Future<bool> showChangePasswordSheet(BuildContext context) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ChangePasswordSheet(),
  );
  return ok == true;
}

class ChangePasswordSheet extends StatefulWidget {
  const ChangePasswordSheet({super.key});

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _old = TextEditingController();
  final _pwd = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _pwd.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// 前端先拦一遍明显错误，后端仍会做同样的校验
  String? _validate() {
    if (_old.text.isEmpty) {
      return '请输入原密码';
    }
    final pwd = _pwd.text;
    if (pwd.length < 8 || pwd.length > 32) {
      return '新密码长度需 8-32 位';
    }
    final hasLetter = pwd.contains(RegExp(r'[A-Za-z]'));
    final hasDigit = pwd.contains(RegExp(r'[0-9]'));
    if (!hasLetter || !hasDigit) {
      return '新密码需同时包含字母和数字';
    }
    if (pwd == _old.text) {
      return '新密码不能与原密码相同';
    }
    if (pwd != _confirm.text) {
      return '两次输入的新密码不一致';
    }
    return null;
  }

  Future<void> _submit() async {
    final err = _validate();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.post('/api/auth/password', body: {
        'oldPassword': _old.text,
        'newPassword': _pwd.text,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '网络异常，请检查服务地址后重试';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF4F6F9),
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8DEE8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('修改密码',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                    child: Column(
                      children: [
                        _field(
                          label: '原密码',
                          controller: _old,
                          hint: '当前登录密码',
                        ),
                        const Divider(height: 1),
                        _field(
                          label: '新密码',
                          controller: _pwd,
                          hint: '8-32 位，需含字母和数字',
                        ),
                        const Divider(height: 1),
                        _field(
                          label: '确认新密码',
                          controller: _confirm,
                          hint: '再输入一次新密码',
                        ),
                      ],
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline, size: 15, color: Color(0xFFCF1322)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(fontSize: 12, color: Color(0xFFCF1322)),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('确认修改'),
                  ),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: Text(
                    '修改成功后当前登录会失效，需用新密码重新登录',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF8A94A6)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(label, style: const TextStyle(fontSize: 12.5, color: Color(0xFF5B6679))),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: _obscure,
              enabled: !_busy,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                hintText: hint,
                hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFFB0B8C6)),
                border: InputBorder.none,
                suffixIcon: label == '原密码'
                    ? IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        iconSize: 18,
                        icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
