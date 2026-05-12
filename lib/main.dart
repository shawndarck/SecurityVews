import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'platform/browser_database.dart';
import 'platform/file_loader.dart';

void main() {
  runApp(const FinanzasApp());
}

class FinanzasApp extends StatelessWidget {
  const FinanzasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Finanzas Amigables',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff4fd7d8)),
        fontFamily: 'Arial',
      ),
      home: const DashboardPage(),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const String _sampleCsv = '''
Mes,Ingresos,Gastos fijos,Gastos variables,Ahorro planeado
Enero,5200000,2650000,880000,600000
Febrero,5200000,2710000,940000,600000
Marzo,5400000,2760000,1010000,650000
Abril,5400000,2810000,760000,650000
Mayo,5600000,2850000,1120000,700000
Junio,5600000,2890000,980000,700000
''';

  final TextEditingController _csvController = TextEditingController(
    text: _sampleCsv.trim(),
  );
  final BrowserDatabase _database = BrowserDatabase();
  late List<MonthFinance> _months = parseFinanceCsv(_sampleCsv);
  bool _useGlassView = true;
  bool _isBooting = true;
  bool _isAuthenticated = false;
  bool _mustResetPassword = false;
  String? _authError;
  String? _importError;
  String? _importMessage;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  @override
  void dispose() {
    _csvController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totals = FinanceTotals.fromMonths(_months);

    if (_isBooting) {
      return const _BootScreen();
    }

    if (!_isAuthenticated) {
      return _LoginScreen(error: _authError, onLogin: _login);
    }

    if (_mustResetPassword) {
      return _PasswordResetScreen(
        email: 'juliancamilo1995@gmail.com',
        error: _authError,
        onResetPassword: _resetPassword,
        onLogout: _logout,
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      child: _useGlassView
          ? _GlassDashboard(
              key: const ValueKey('glass'),
              months: _months,
              totals: totals,
              csvController: _csvController,
              importError: _importError,
              importMessage: _importMessage,
              onImport: _importCsv,
              onPickFile: _pickFinanceFile,
              onToggleView: () => setState(() => _useGlassView = false),
              onLogout: _logout,
            )
          : _ClassicDashboard(
              key: const ValueKey('classic'),
              months: _months,
              totals: totals,
              csvController: _csvController,
              importError: _importError,
              importMessage: _importMessage,
              onImport: _importCsv,
              onPickFile: _pickFinanceFile,
              onToggleView: () => setState(() => _useGlassView = true),
              onLogout: _logout,
            ),
    );
  }

  Future<void> _restoreSession() async {
    final session = await _database.loadSession();
    final admin = await _database.loadAdmin();
    if (!mounted) return;
    setState(() {
      _isAuthenticated = session == admin.email;
      _mustResetPassword = _isAuthenticated && admin.mustResetPassword;
      _isBooting = false;
    });
  }

  Future<void> _login(String email, String password) async {
    final admin = await _database.loadAdmin();
    if (email.trim().toLowerCase() != admin.email ||
        password != admin.password) {
      setState(() {
        _authError = 'Correo o contraseña incorrectos.';
      });
      return;
    }

    await _database.saveSession(admin.email);
    setState(() {
      _isAuthenticated = true;
      _mustResetPassword = admin.mustResetPassword;
      _authError = null;
    });
  }

  Future<void> _resetPassword(String password) async {
    if (password.length < 8) {
      setState(
        () => _authError = 'La contraseña debe tener al menos 8 caracteres.',
      );
      return;
    }
    await _database.saveAdminPassword(password);
    await _database.saveSession('juliancamilo1995@gmail.com');
    setState(() {
      _mustResetPassword = false;
      _authError = null;
    });
  }

  Future<void> _logout() async {
    await _database.clearSession();
    setState(() {
      _isAuthenticated = false;
      _mustResetPassword = false;
      _authError = null;
    });
  }

  void _importCsv() {
    try {
      final parsed = parseFinanceInput(_csvController.text);
      setState(() {
        _months = parsed;
        _importError = null;
        _importMessage = 'Datos actualizados correctamente.';
      });
    } on FormatException catch (error) {
      setState(() {
        _importError = error.message;
        _importMessage = null;
      });
    }
  }

  Future<void> _pickFinanceFile() async {
    final file = await pickFinanceFile();
    if (file == null) return;
    if (file.content.startsWith('__XLSX_NOT_SUPPORTED__')) {
      setState(() {
        _importError = file.content.split('\n').skip(1).join('\n');
        _importMessage = null;
      });
      return;
    }
    _csvController.text = file.content;
    try {
      final parsed = parseFinanceInput(file.content);
      setState(() {
        _months = parsed;
        _importError = null;
        _importMessage = 'Archivo cargado: ${file.name}';
      });
    } on FormatException catch (error) {
      setState(() {
        _importError = error.message;
        _importMessage = null;
      });
    }
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xff080b16),
      body: Center(child: CircularProgressIndicator(color: Color(0xff5ee7df))),
    );
  }
}

class _LoginScreen extends StatefulWidget {
  const _LoginScreen({required this.error, required this.onLogin});

  final String? error;
  final Future<void> Function(String email, String password) onLogin;

  @override
  State<_LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<_LoginScreen> {
  final _emailController = TextEditingController(
    text: 'juliancamilo1995@gmail.com',
  );
  final _passwordController = TextEditingController(text: 'admin123');
  bool _isBusy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _LiquidBackground()),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: _GlassSurface(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _GlassBadge(text: 'Base de datos local'),
                      const SizedBox(height: 20),
                      const Text(
                        'Iniciar sesion',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Georgia',
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Usuario administrador creado por defecto. En el primer acceso se obliga a cambiar la contraseña.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.68),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _GlassTextField(
                        controller: _emailController,
                        label: 'Correo',
                        icon: Icons.email_outlined,
                      ),
                      const SizedBox(height: 14),
                      _GlassTextField(
                        controller: _passwordController,
                        label: 'Contraseña temporal',
                        icon: Icons.lock_outline,
                        obscureText: true,
                      ),
                      if (widget.error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          widget.error!,
                          style: const TextStyle(color: Color(0xffffb4a8)),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: _GlassButton(
                          icon: Icons.login,
                          label: _isBusy ? 'Entrando...' : 'Entrar',
                          onPressed: _isBusy ? () {} : _submit,
                          isPrimary: true,
                          centered: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Nota: el correo de recuperacion real requiere backend o servicio de autenticacion. Esta version web estatica no envia emails para no exponer credenciales.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.48),
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _isBusy = true);
    await widget.onLogin(_emailController.text, _passwordController.text);
    if (mounted) setState(() => _isBusy = false);
  }
}

class _PasswordResetScreen extends StatefulWidget {
  const _PasswordResetScreen({
    required this.email,
    required this.error,
    required this.onResetPassword,
    required this.onLogout,
  });

  final String email;
  final String? error;
  final Future<void> Function(String password) onResetPassword;
  final VoidCallback onLogout;

  @override
  State<_PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<_PasswordResetScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isBusy = false;
  String? _localError;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _LiquidBackground()),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _GlassSurface(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _GlassBadge(text: 'Accion requerida'),
                      const SizedBox(height: 20),
                      const Text(
                        'Restablece tu contraseña',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Georgia',
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Cuenta: ${widget.email}. Por seguridad, la contraseña temporal solo sirve para entrar la primera vez.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.68),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 22),
                      _GlassTextField(
                        controller: _passwordController,
                        label: 'Nueva contraseña',
                        icon: Icons.password,
                        obscureText: true,
                      ),
                      const SizedBox(height: 14),
                      _GlassTextField(
                        controller: _confirmController,
                        label: 'Confirmar contraseña',
                        icon: Icons.verified_user_outlined,
                        obscureText: true,
                      ),
                      if ((_localError ?? widget.error) != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          (_localError ?? widget.error)!,
                          style: const TextStyle(color: Color(0xffffb4a8)),
                        ),
                      ],
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: _GlassButton(
                              icon: Icons.save,
                              label: _isBusy ? 'Guardando...' : 'Guardar',
                              onPressed: _isBusy ? () {} : _submit,
                              isPrimary: true,
                              centered: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          _GlassButton(
                            icon: Icons.logout,
                            label: 'Salir',
                            onPressed: widget.onLogout,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Pendiente para produccion: conectar Supabase/Firebase/API propia para enviar el enlace al correo directamente.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.48),
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_passwordController.text != _confirmController.text) {
      setState(() => _localError = 'Las contraseñas no coinciden.');
      return;
    }
    setState(() {
      _isBusy = true;
      _localError = null;
    });
    await widget.onResetPassword(_passwordController.text);
    if (mounted) setState(() => _isBusy = false);
  }
}

class _GlassTextField extends StatelessWidget {
  const _GlassTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.66)),
        prefixIcon: Icon(icon, color: const Color(0xff9df8ef)),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xff5ee7df)),
        ),
      ),
    );
  }
}

class _GlassDashboard extends StatelessWidget {
  const _GlassDashboard({
    super.key,
    required this.months,
    required this.totals,
    required this.csvController,
    required this.importError,
    required this.importMessage,
    required this.onImport,
    required this.onPickFile,
    required this.onToggleView,
    required this.onLogout,
  });

  final List<MonthFinance> months;
  final FinanceTotals totals;
  final TextEditingController csvController;
  final String? importError;
  final String? importMessage;
  final VoidCallback onImport;
  final VoidCallback onPickFile;
  final VoidCallback onToggleView;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _LiquidBackground()),
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                    child: _GlassTopBar(
                      onToggleView: onToggleView,
                      onLogout: onLogout,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 34),
                    child: _GlassHero(totals: totals, onPickFile: onPickFile),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: _GlassStats(totals: totals),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 980;
                        final chart = _GlassPanel(
                          title: 'Flujo mensual',
                          subtitle: 'Ingresos, gastos y dinero libre',
                          child: SizedBox(
                            height: 330,
                            child: CustomPaint(
                              painter: FinanceChartPainter(
                                months,
                                incomeColor: const Color(0xff5ee7df),
                                expenseColor: const Color(0xffff9b7a),
                                freeColor: const Color(0xffb490f5),
                                gridColor: Colors.white.withValues(alpha: 0.13),
                                labelColor: Colors.white.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                            ),
                          ),
                        );
                        final import = _GlassImportPanel(
                          controller: csvController,
                          error: importError,
                          message: importMessage,
                          onImport: onImport,
                          onPickFile: onPickFile,
                        );
                        if (!wide) {
                          return Column(
                            children: [
                              chart,
                              const SizedBox(height: 18),
                              import,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 7, child: chart),
                            const SizedBox(width: 18),
                            Expanded(flex: 5, child: import),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 34),
                    child: _GlassMonthTable(months: months),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassTopBar extends StatelessWidget {
  const _GlassTopBar({required this.onToggleView, required this.onLogout});

  final VoidCallback onToggleView;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const _GlassBadge(text: 'Open Source - Web primero'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _GlassButton(
              icon: Icons.keyboard_return,
              label: 'Volver a vista anterior',
              onPressed: onToggleView,
            ),
            _GlassButton(
              icon: Icons.logout,
              label: 'Salir',
              onPressed: onLogout,
            ),
          ],
        ),
      ],
    );
  }
}

class _GlassHero extends StatelessWidget {
  const _GlassHero({required this.totals, required this.onPickFile});

  final FinanceTotals totals;
  final VoidCallback onPickFile;

  @override
  Widget build(BuildContext context) {
    final status = totals.status;
    return Column(
      children: [
        const Text(
          'PRESUPUESTO PERSONAL · LIQUID GLASS',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.7,
          ),
        ),
        const SizedBox(height: 22),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Colors.white, Color(0xff9df8ef), Color(0xff85c7ff)],
          ).createShader(bounds),
          child: const Text(
            'Finanzas\nAmigables',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 82,
              height: 0.95,
              fontFamily: 'Georgia',
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Text(
            'Mira tus ingresos, gastos y ahorro mensual con una lectura simple: cuanto queda libre, cuando conviene bajar el ritmo y cuando puedes darte gustos.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 16,
              height: 1.65,
            ),
          ),
        ),
        const SizedBox(height: 26),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _GlassButton(
              icon: Icons.upload_file,
              label: 'Importar Excel',
              onPressed: onPickFile,
              isPrimary: true,
            ),
            _GlassButton(
              icon: status.icon,
              label: status.shortLabel,
              onPressed: () {},
            ),
          ],
        ),
      ],
    );
  }
}

class _GlassStats extends StatelessWidget {
  const _GlassStats({required this.totals});

  final FinanceTotals totals;

  @override
  Widget build(BuildContext context) {
    final stats = [
      _StatItem('Ingresos', totals.averageIncome, Icons.trending_up),
      _StatItem('Gastos', totals.averageExpenses, Icons.receipt_long),
      _StatItem('Libre', totals.averageFreeMoney, Icons.wallet),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 3 : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            mainAxisExtent: 128,
          ),
          itemCount: stats.length,
          itemBuilder: (context, index) {
            final stat = stats[index];
            return _GlassSurface(
              padding: const EdgeInsets.all(22),
              child: Row(
                children: [
                  Icon(stat.icon, color: const Color(0xff9df8ef), size: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          formatCurrency(stat.value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xffcafff8),
                            fontFamily: 'Georgia',
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          stat.label,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.56),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _GlassSurface(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'Georgia',
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 12,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              const _GlassBadge(text: 'Live'),
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _GlassImportPanel extends StatelessWidget {
  const _GlassImportPanel({
    required this.controller,
    required this.error,
    required this.message,
    required this.onImport,
    required this.onPickFile,
  });

  final TextEditingController controller;
  final String? error;
  final String? message;
  final VoidCallback onImport;
  final VoidCallback onPickFile;

  @override
  Widget build(BuildContext context) {
    return _GlassPanel(
      title: 'Importar datos',
      subtitle: 'Pega CSV o una tabla copiada desde Excel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Puedes pegar una tabla mensual o cargar un CSV/TSV exportado desde Excel con secciones llamadas sueldos y gastos.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
          ),
          const SizedBox(height: 12),
          _GlassButton(
            icon: Icons.file_open,
            label: 'Cargar Excel / CSV',
            onPressed: onPickFile,
            isPrimary: true,
            centered: true,
          ),
          const SizedBox(height: 10),
          Text(
            'Formato recomendado: una seccion "sueldos" con los ingresos y otra "gastos" con los egresos. La app suma el total de cada tabla por mes.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.54),
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: controller,
            minLines: 9,
            maxLines: 12,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'Consolas',
              fontSize: 13,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.08),
              errorText: error,
              errorStyle: const TextStyle(color: Color(0xffffb4a8)),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.16),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: const BorderSide(color: Color(0xff5ee7df)),
              ),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(
              message!,
              style: const TextStyle(color: Color(0xff9df8ef), fontSize: 13),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: _GlassButton(
              icon: Icons.auto_graph,
              label: 'Actualizar tablero',
              onPressed: onImport,
              isPrimary: true,
              centered: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassMonthTable extends StatelessWidget {
  const _GlassMonthTable({required this.months});

  final List<MonthFinance> months;

  @override
  Widget build(BuildContext context) {
    return _GlassPanel(
      title: 'Detalle por mes',
      subtitle: 'Estado de margen despues de gastos y ahorro',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingTextStyle: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
          dataTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
          columns: const [
            DataColumn(label: Text('Mes')),
            DataColumn(label: Text('Ingresos'), numeric: true),
            DataColumn(label: Text('Gastos'), numeric: true),
            DataColumn(label: Text('Ahorro'), numeric: true),
            DataColumn(label: Text('Libre'), numeric: true),
            DataColumn(label: Text('Estado')),
          ],
          rows: months.map((month) {
            final status = FinanceStatus.fromFreeMoney(month.freeMoney);
            return DataRow(
              cells: [
                DataCell(Text(month.month)),
                DataCell(Text(formatCurrency(month.income))),
                DataCell(Text(formatCurrency(month.expenses))),
                DataCell(Text(formatCurrency(month.plannedSavings))),
                DataCell(Text(formatCurrency(month.freeMoney))),
                DataCell(_GlassBadge(text: status.shortLabel)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _GlassSurface extends StatelessWidget {
  const _GlassSurface({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 32,
              offset: const Offset(0, 14),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.08),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.22),
              Colors.white.withValues(alpha: 0.07),
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
    this.centered = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style:
          FilledButton.styleFrom(
            alignment: centered ? Alignment.center : null,
            foregroundColor: Colors.white,
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ).copyWith(
            backgroundColor: WidgetStateProperty.all(
              isPrimary
                  ? const Color(0xff35c7d0).withValues(alpha: 0.45)
                  : Colors.white.withValues(alpha: 0.14),
            ),
            side: WidgetStateProperty.all(
              BorderSide(
                color: isPrimary
                    ? const Color(0xff8df4ef).withValues(alpha: 0.6)
                    : Colors.white.withValues(alpha: 0.24),
              ),
            ),
          ),
    );
  }
}

class _GlassBadge extends StatelessWidget {
  const _GlassBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xff5ee7df).withValues(alpha: 0.14),
        border: Border.all(
          color: const Color(0xff5ee7df).withValues(alpha: 0.34),
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Color(0xffcafff8),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _ClassicDashboard extends StatelessWidget {
  const _ClassicDashboard({
    super.key,
    required this.months,
    required this.totals,
    required this.csvController,
    required this.importError,
    required this.importMessage,
    required this.onImport,
    required this.onPickFile,
    required this.onToggleView,
    required this.onLogout,
  });

  final List<MonthFinance> months;
  final FinanceTotals totals;
  final TextEditingController csvController;
  final String? importError;
  final String? importMessage;
  final VoidCallback onImport;
  final VoidCallback onPickFile;
  final VoidCallback onToggleView;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff6f4ee),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                child: Row(
                  children: [
                    const Icon(
                      Icons.savings_outlined,
                      color: Color(0xff246b5a),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Finanzas Amigables',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: onToggleView,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Ir a Liquid Glass'),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: onLogout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Salir'),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _ClassicStatus(totals: totals),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _ClassicStats(totals: totals),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 980;
                    final chart = _ClassicPanel(
                      title: 'Flujo mensual',
                      child: SizedBox(
                        height: 320,
                        child: CustomPaint(
                          painter: FinanceChartPainter(months),
                        ),
                      ),
                    );
                    final import = _ClassicImportPanel(
                      controller: csvController,
                      error: importError,
                      message: importMessage,
                      onImport: onImport,
                      onPickFile: onPickFile,
                    );
                    if (!wide) {
                      return Column(
                        children: [chart, const SizedBox(height: 18), import],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: chart),
                        const SizedBox(width: 18),
                        Expanded(flex: 5, child: import),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassicStatus extends StatelessWidget {
  const _ClassicStatus({required this.totals});

  final FinanceTotals totals;

  @override
  Widget build(BuildContext context) {
    final status = totals.status;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: status.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: status.color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(status.icon, color: status.color, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: status.color,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(status.message),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassicStats extends StatelessWidget {
  const _ClassicStats({required this.totals});

  final FinanceTotals totals;

  @override
  Widget build(BuildContext context) {
    final stats = [
      _StatItem('Ingresos promedio', totals.averageIncome, Icons.trending_up),
      _StatItem('Gastos promedio', totals.averageExpenses, Icons.receipt_long),
      _StatItem('Libre promedio', totals.averageFreeMoney, Icons.wallet),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 800 ? 3 : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 120,
          ),
          itemCount: stats.length,
          itemBuilder: (context, index) => _ClassicPanel(
            title: stats[index].label,
            child: Text(
              formatCurrency(stats[index].value),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
          ),
        );
      },
    );
  }
}

class _ClassicImportPanel extends StatelessWidget {
  const _ClassicImportPanel({
    required this.controller,
    required this.error,
    required this.message,
    required this.onImport,
    required this.onPickFile,
  });

  final TextEditingController controller;
  final String? error;
  final String? message;
  final VoidCallback onImport;
  final VoidCallback onPickFile;

  @override
  Widget build(BuildContext context) {
    return _ClassicPanel(
      title: 'Importar desde Excel',
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onPickFile,
              icon: const Icon(Icons.file_open),
              label: const Text('Cargar Excel / CSV'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            minLines: 9,
            maxLines: 12,
            decoration: InputDecoration(
              errorText: error,
              border: const OutlineInputBorder(),
            ),
            style: const TextStyle(fontFamily: 'Consolas', fontSize: 13),
          ),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(message!, style: const TextStyle(color: Color(0xff246b5a))),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.upload_file),
              label: const Text('Actualizar tablero'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassicPanel extends StatelessWidget {
  const _ClassicPanel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xffe1ddd3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _LiquidBackground extends StatefulWidget {
  const _LiquidBackground();

  @override
  State<_LiquidBackground> createState() => _LiquidBackgroundState();
}

class _LiquidBackgroundState extends State<_LiquidBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: _LiquidBackgroundPainter(_controller.value),
        );
      },
    );
  }
}

class _LiquidBackgroundPainter extends CustomPainter {
  const _LiquidBackgroundPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff080b16), Color(0xff11172b), Color(0xff10101b)],
      ).createShader(rect);
    canvas.drawRect(rect, base);

    void wash(Offset center, double radius, List<Color> colors) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: colors,
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    wash(
      Offset(
        size.width * (0.12 + 0.03 * math.sin(t * math.pi * 2)),
        size.height * 0.05,
      ),
      size.shortestSide * 0.78,
      [const Color(0xff45d9e7).withValues(alpha: 0.48), Colors.transparent],
    );
    wash(
      Offset(
        size.width * 0.88,
        size.height * (0.55 + 0.05 * math.cos(t * math.pi * 2)),
      ),
      size.shortestSide * 0.72,
      [const Color(0xffb34fe7).withValues(alpha: 0.42), Colors.transparent],
    );
    wash(
      Offset(size.width * 0.58, size.height * 0.62),
      size.shortestSide * 0.58,
      [const Color(0xffffbc83).withValues(alpha: 0.32), Colors.transparent],
    );
  }

  @override
  bool shouldRepaint(covariant _LiquidBackgroundPainter oldDelegate) {
    return oldDelegate.t != t;
  }
}

class FinanceChartPainter extends CustomPainter {
  FinanceChartPainter(
    this.months, {
    this.incomeColor = const Color(0xff246b5a),
    this.expenseColor = const Color(0xffb04f31),
    this.freeColor = const Color(0xff3d5f8a),
    this.gridColor = const Color(0xffd8d2c5),
    this.labelColor = const Color(0xff566662),
  });

  final List<MonthFinance> months;
  final Color incomeColor;
  final Color expenseColor;
  final Color freeColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (months.isEmpty) return;

    final axisPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final labelPainter = TextPainter(textDirection: TextDirection.ltr);
    final chartRect = Rect.fromLTWH(48, 10, size.width - 58, size.height - 58);
    final maxValue = months
        .map((month) => math.max(month.income, month.totalOutflow))
        .reduce(math.max);
    final safeMax = maxValue <= 0 ? 1.0 : maxValue * 1.12;

    for (var i = 0; i <= 4; i++) {
      final y = chartRect.bottom - (chartRect.height * i / 4);
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        axisPaint,
      );
    }

    final slot = chartRect.width / months.length;
    final barWidth = math.min(22.0, slot * 0.18);

    for (var index = 0; index < months.length; index++) {
      final month = months[index];
      final center = chartRect.left + slot * index + slot / 2;
      _drawBar(
        canvas,
        chartRect,
        center - barWidth - 3,
        barWidth,
        month.income,
        safeMax,
        incomeColor,
      );
      _drawBar(
        canvas,
        chartRect,
        center + 3,
        barWidth,
        month.totalOutflow,
        safeMax,
        expenseColor,
      );
      final freeY =
          chartRect.bottom -
          (chartRect.height *
              math.max(month.freeMoney, 0).toDouble() /
              safeMax);
      canvas.drawCircle(Offset(center, freeY), 5, Paint()..color = freeColor);

      labelPainter.text = TextSpan(
        text: month.month.length > 3
            ? month.month.substring(0, 3)
            : month.month,
        style: TextStyle(color: labelColor, fontSize: 11),
      );
      labelPainter.layout();
      labelPainter.paint(
        canvas,
        Offset(center - labelPainter.width / 2, chartRect.bottom + 12),
      );
    }
  }

  void _drawBar(
    Canvas canvas,
    Rect chartRect,
    double left,
    double width,
    double value,
    double maxValue,
    Color color,
  ) {
    final height = chartRect.height * value / maxValue;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, chartRect.bottom - height, width, height),
      const Radius.circular(4),
    );
    canvas.drawRRect(rect, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant FinanceChartPainter oldDelegate) {
    return oldDelegate.months != months;
  }
}

class MonthFinance {
  const MonthFinance({
    required this.month,
    required this.income,
    required this.fixedExpenses,
    required this.variableExpenses,
    required this.plannedSavings,
  });

  final String month;
  final double income;
  final double fixedExpenses;
  final double variableExpenses;
  final double plannedSavings;

  double get expenses => fixedExpenses + variableExpenses;
  double get totalOutflow => expenses + plannedSavings;
  double get freeMoney => income - totalOutflow;
}

class FinanceTotals {
  const FinanceTotals({
    required this.averageIncome,
    required this.averageExpenses,
    required this.averagePlannedSavings,
    required this.averageFreeMoney,
  });

  final double averageIncome;
  final double averageExpenses;
  final double averagePlannedSavings;
  final double averageFreeMoney;

  FinanceStatus get status => FinanceStatus.fromFreeMoney(averageFreeMoney);

  factory FinanceTotals.fromMonths(List<MonthFinance> months) {
    double average(double Function(MonthFinance month) pick) {
      if (months.isEmpty) return 0;
      return months.map(pick).reduce((a, b) => a + b) / months.length;
    }

    return FinanceTotals(
      averageIncome: average((month) => month.income),
      averageExpenses: average((month) => month.expenses),
      averagePlannedSavings: average((month) => month.plannedSavings),
      averageFreeMoney: average((month) => month.freeMoney),
    );
  }
}

class FinanceStatus {
  const FinanceStatus({
    required this.title,
    required this.shortLabel,
    required this.message,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String title;
  final String shortLabel;
  final String message;
  final IconData icon;
  final Color color;
  final Color background;

  static FinanceStatus fromFreeMoney(double freeMoney) {
    if (freeMoney < 0) {
      return const FinanceStatus(
        title: 'No hay plata libre para extras',
        shortLabel: 'Sin margen',
        message: 'Tus gastos y ahorro planeado superan los ingresos.',
        icon: Icons.warning_amber_rounded,
        color: Color(0xff9d3030),
        background: Color(0xffffefed),
      );
    }
    if (freeMoney < 300000) {
      return const FinanceStatus(
        title: 'Hay margen, pero es estrecho',
        shortLabel: 'Cuidado',
        message:
            'Puedes gastar un poco, aunque cualquier compra grande puede apretar el mes.',
        icon: Icons.info_outline,
        color: Color(0xff9a611b),
        background: Color(0xfffff4df),
      );
    }
    return const FinanceStatus(
      title: 'Tienes margen para gastos extra',
      shortLabel: 'Disponible',
      message: 'Despues de gastos y ahorro planeado queda dinero libre.',
      icon: Icons.check_circle_outline,
      color: Color(0xff246b5a),
      background: Color(0xffe8f4ed),
    );
  }
}

class _StatItem {
  const _StatItem(this.label, this.value, this.icon);

  final String label;
  final double value;
  final IconData icon;
}

List<MonthFinance> parseFinanceCsv(String input) {
  return _parseMonthlyCsv(input);
}

List<MonthFinance> parseFinanceInput(String input) {
  final workbook = _parseWorkbookTables(input);
  if (workbook.isNotEmpty) return workbook;
  return _parseMonthlyCsv(input);
}

List<MonthFinance> _parseWorkbookTables(String input) {
  final lines = input
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  final months = <String>{};
  final incomeByMonth = <String, double>{};
  final expensesByMonth = <String, double>{};
  String? currentTable;

  for (final rawLine in lines) {
    final columns = _splitFinanceLine(rawLine)
        .map((column) => column.trim())
        .where((column) => column.isNotEmpty)
        .toList();
    if (columns.isEmpty) continue;

    final first = _normalizeLabel(columns.first);
    if (first == 'sueldos' || first == 'gastos') {
      currentTable = first;
      continue;
    }

    final tableColumn = columns.indexWhere((column) {
      final normalized = _normalizeLabel(column);
      return normalized == 'sueldos' || normalized == 'gastos';
    });
    final inlineTable = tableColumn >= 0
        ? _normalizeLabel(columns[tableColumn])
        : null;
    final table = inlineTable ?? currentTable;
    if (table == null) continue;

    if (columns.any((column) => _normalizeLabel(column) == 'mes') ||
        columns.any((column) => _normalizeLabel(column).contains('valor'))) {
      continue;
    }

    final month = _detectMonth(columns);
    final total = columns
        .where((column) => column != month)
        .map(_tryParseMoney)
        .whereType<double>()
        .fold(0.0, (sum, value) => sum + value);

    if (month == null || total == 0) continue;

    months.add(month);
    final target = table == 'sueldos' ? incomeByMonth : expensesByMonth;
    target[month] = (target[month] ?? 0) + total;
  }

  if (months.isEmpty) return const [];

  final orderedMonths = months.toList()
    ..sort((a, b) => _monthSortValue(a).compareTo(_monthSortValue(b)));

  return orderedMonths.map((month) {
    return MonthFinance(
      month: month,
      income: incomeByMonth[month] ?? 0,
      fixedExpenses: 0,
      variableExpenses: expensesByMonth[month] ?? 0,
      plannedSavings: 0,
    );
  }).toList();
}

List<MonthFinance> _parseMonthlyCsv(String input) {
  final lines = input
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  if (lines.length < 2) {
    throw const FormatException('Pega al menos una fila de datos.');
  }

  final parsed = <MonthFinance>[];
  for (final line in lines.skip(1)) {
    final columns = _splitFinanceLine(line);
    if (columns.length < 5) {
      throw const FormatException(
        'Cada fila debe tener Mes, Ingresos, Gastos fijos, Gastos variables y Ahorro planeado.',
      );
    }
    parsed.add(
      MonthFinance(
        month: columns[0].trim(),
        income: parseMoney(columns[1]),
        fixedExpenses: parseMoney(columns[2]),
        variableExpenses: parseMoney(columns[3]),
        plannedSavings: parseMoney(columns[4]),
      ),
    );
  }

  if (parsed.isEmpty) {
    throw const FormatException('No encontre meses para mostrar.');
  }
  return parsed;
}

List<String> _splitFinanceLine(String line) {
  if (line.contains('\t')) return line.split('\t');
  if (line.contains(';')) return line.split(';');
  return line.split(',');
}

String _normalizeLabel(String value) {
  return value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
}

String? _detectMonth(List<String> columns) {
  final monthNames = {
    'enero': 'Enero',
    'febrero': 'Febrero',
    'marzo': 'Marzo',
    'abril': 'Abril',
    'mayo': 'Mayo',
    'junio': 'Junio',
    'julio': 'Julio',
    'agosto': 'Agosto',
    'septiembre': 'Septiembre',
    'setiembre': 'Septiembre',
    'octubre': 'Octubre',
    'noviembre': 'Noviembre',
    'diciembre': 'Diciembre',
  };

  for (final column in columns) {
    final normalized = _normalizeLabel(column);
    if (monthNames.containsKey(normalized)) return monthNames[normalized];
  }

  for (final column in columns) {
    if (_tryParseMoney(column) == null &&
        _normalizeLabel(column) != 'sueldos' &&
        _normalizeLabel(column) != 'gastos') {
      return column.trim();
    }
  }

  return null;
}

int _monthSortValue(String month) {
  const order = {
    'enero': 1,
    'febrero': 2,
    'marzo': 3,
    'abril': 4,
    'mayo': 5,
    'junio': 6,
    'julio': 7,
    'agosto': 8,
    'septiembre': 9,
    'octubre': 10,
    'noviembre': 11,
    'diciembre': 12,
  };
  return order[_normalizeLabel(month)] ?? 99;
}

double parseMoney(String rawValue) {
  final value = _tryParseMoney(rawValue);
  if (value == null) {
    throw FormatException('No pude leer el valor "$rawValue".');
  }
  return value;
}

double? _tryParseMoney(String rawValue) {
  final normalized = rawValue
      .replaceAll(r'$', '')
      .replaceAll('COP', '')
      .replaceAll(' ', '')
      .trim();
  final decimalComma = RegExp(r',\d{1,2}$').hasMatch(normalized);
  final clean = decimalComma
      ? normalized.replaceAll('.', '').replaceAll(',', '.')
      : normalized.replaceAll(RegExp(r'[,.]'), '');
  final value = double.tryParse(clean);
  return value;
}

String formatCurrency(double value) {
  final rounded = value.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < rounded.length; i++) {
    final fromRight = rounded.length - i;
    buffer.write(rounded[i]);
    if (fromRight > 1 && fromRight % 3 == 1) buffer.write('.');
  }
  final sign = value < 0 ? '-' : '';
  return '$sign\$${buffer.toString()}';
}
