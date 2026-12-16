import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/product.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _userCtrl = TextEditingController(text: 'admin');
  final TextEditingController _passCtrl = TextEditingController(text: 'admin');

  UserRole _selectedRole = UserRole.admin;
  PriceTier _selectedCustomerLevel = PriceTier.umum;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorText;
  String _selectedBranch = 'ARA-SATU';

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _selectRole(UserRole role) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedRole = role;
      _errorText = null;
      if (role == UserRole.admin) {
        _userCtrl.text = 'admin';
        _passCtrl.text = 'admin';
      } else if (role == UserRole.kasir) {
        _userCtrl.text = 'kasir';
        _passCtrl.text = 'kasir';
      } else {
        _applyCustomerLevelCredentials(_selectedCustomerLevel);
      }
    });
  }

  void _selectCustomerLevel(PriceTier tier) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedCustomerLevel = tier;
      _errorText = null;
      _applyCustomerLevelCredentials(tier);
    });
  }

  void _applyCustomerLevelCredentials(PriceTier tier) {
    switch (tier) {
      case PriceTier.umum:
        _userCtrl.text = 'umum';
        _passCtrl.text = 'umum';
      case PriceTier.reseler:
        _userCtrl.text = 'reseler';
        _passCtrl.text = 'reseler';
      case PriceTier.khusus:
        _userCtrl.text = 'khusus';
        _passCtrl.text = 'khusus';
    }
  }

  Future<void> _submit() async {
    HapticFeedback.lightImpact();
    final user = _userCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    if (user.isEmpty || pass.isEmpty) {
      setState(() => _errorText = 'Silakan isi Username dan Password');
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final store = context.read<StoreProvider>();
    if (store.isLoginLocked) {
      setState(() {
        _submitting = false;
        _errorText =
            'Login dikunci sementara (${store.lockoutRemainingSeconds} detik) karena terlalu banyak percobaan gagal.';
      });
      return;
    }

    final ok = await store.login(
      username: user,
      password: pass,
      branchCode: _selectedRole == UserRole.admin ? _selectedBranch : 'ARA-SATU',
    );

    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (!ok) {
        if (store.isLoginLocked) {
          _errorText =
              'Keamanan: Login dikunci ${store.lockoutRemainingSeconds} detik setelah 5x salah password.';
        } else {
          final sisa =
              StoreProvider.maxFailedAttempts - store.failedLoginAttempts;
          _errorText =
              'Username atau password salah (sisa percobaan: $sisa kali).';
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final isDark = store.isDarkMode;
    final branches = store.branches;
    final branchCodes = branches.map((b) => b.code).toList();
    if (branchCodes.isNotEmpty && !branchCodes.contains(_selectedBranch)) {
      _selectedBranch = branchCodes.first;
    }

    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkSurfaceBg : const Color(0xFFFAF6F6),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Curved Crimson Brand Header
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.of(context).padding.top + 28,
                24,
                42,
              ),
              decoration: BoxDecoration(
                gradient: isDark
                    ? AppTheme.darkRedHeroGradient
                    : AppTheme.redHeroGradient,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(34),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryRed.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/logo_gsi.png',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'TokoAra',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Aplikasi Kasir & Belanja Toko • Griya Sarana Informatika',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            // Clean Floating Login Card
            Transform.translate(
              offset: const Offset(0, -24),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Card(
                    elevation: 6,
                    shadowColor: AppTheme.primaryRed.withValues(alpha: 0.14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Masuk Sebagai',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          // 3 Big Visual Role Selector Cards: Admin | Kasir | Pelanggan
                          Row(
                            children: [
                              Expanded(
                                child: _RoleOptionCard(
                                  icon: Icons.admin_panel_settings_rounded,
                                  label: 'Admin',
                                  selected: _selectedRole == UserRole.admin,
                                  onTap: () => _selectRole(UserRole.admin),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _RoleOptionCard(
                                  icon: Icons.point_of_sale_rounded,
                                  label: 'Kasir',
                                  selected: _selectedRole == UserRole.kasir,
                                  onTap: () => _selectRole(UserRole.kasir),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _RoleOptionCard(
                                  icon: Icons.workspace_premium_rounded,
                                  label: 'Pelanggan',
                                  selected: _selectedRole == UserRole.pelanggan,
                                  onTap: () => _selectRole(UserRole.pelanggan),
                                ),
                              ),
                            ],
                          ),

                          // Pelanggan Level Selector (Umum / Reseller / Khusus)
                          if (_selectedRole == UserRole.pelanggan) ...[
                            const SizedBox(height: 14),
                            const Text(
                              'Pilih Level Pelanggan',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _LevelChip(
                                  label: 'Umum',
                                  subtitle: 'Reguler',
                                  selected:
                                      _selectedCustomerLevel == PriceTier.umum,
                                  onTap: () =>
                                      _selectCustomerLevel(PriceTier.umum),
                                ),
                                const SizedBox(width: 6),
                                _LevelChip(
                                  label: 'Reseller',
                                  subtitle: 'Mitra',
                                  selected: _selectedCustomerLevel ==
                                      PriceTier.reseler,
                                  onTap: () =>
                                      _selectCustomerLevel(PriceTier.reseler),
                                ),
                                const SizedBox(width: 6),
                                _LevelChip(
                                  label: 'Khusus',
                                  subtitle: 'Grosir VIP',
                                  selected: _selectedCustomerLevel ==
                                      PriceTier.khusus,
                                  onTap: () =>
                                      _selectCustomerLevel(PriceTier.khusus),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 18),
                          TextField(
                            controller: _userCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Username',
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                color: AppTheme.primaryRed,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                color: AppTheme.primaryRed,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                          ),

                          if (_selectedRole == UserRole.admin &&
                              branchCodes.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedBranch,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Cabang Toko',
                                prefixIcon: Icon(
                                  Icons.store_mall_directory_outlined,
                                  color: AppTheme.primaryRed,
                                ),
                              ),
                              items: branches
                                  .map(
                                    (b) => DropdownMenuItem(
                                      value: b.code,
                                      child: Text(
                                        '${b.name} (${b.code})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _selectedBranch = v);
                                }
                              },
                            ),
                          ],

                          if (_errorText != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryRed.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _errorText!,
                                style: const TextStyle(
                                  color: AppTheme.primaryRed,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 18),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              textStyle: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: _submitting ? null : _submit,
                            child: _submitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Masuk ke TokoAra'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Text(
                'TokoAra • Jl. RE Martadinata No. 9, Tasikmalaya',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOptionCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primaryRed
              : AppTheme.primaryRed.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AppTheme.primaryRed
                : AppTheme.primaryRed.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 24,
              color: selected ? Colors.white : AppTheme.primaryRed,
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppTheme.primaryRed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _LevelChip({
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primaryRed.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.primaryRed : Colors.grey.shade300,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? AppTheme.primaryRed : null,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
