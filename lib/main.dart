import 'dart:convert';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'src/barcode_scanner_page.dart';
import 'src/white_box_logic.dart';

void main() {
  runApp(const SmartPantryApp());
}

const _green = Color(0xFF315C43);
const _lightGreen = Color(0xFFE9F1E8);
const _ink = Color(0xFF202A22);
const _muted = Color(0xFF778078);
const _background = Color(0xFFF7F8F4);

double _dialogContentWidth(BuildContext context, double preferredWidth) {
  final availableWidth = MediaQuery.sizeOf(context).width - 80;
  return availableWidth > 0 && availableWidth < preferredWidth
      ? availableWidth
      : preferredWidth;
}

class SmartPantryApp extends StatefulWidget {
  const SmartPantryApp({super.key});

  @override
  State<SmartPantryApp> createState() => _SmartPantryAppState();
}

class _SmartPantryAppState extends State<SmartPantryApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  int _selectedIndex = 0;
  bool _isReady = false;
  String? _startupError;
  DemoAccount? _currentAccount;
  FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;
  StreamSubscription<User?>? _authSubscription;
  final List<ChatMessage> _messages = [];
  final List<PantryItem> _pantryItems = [];
  final List<ShoppingItem> _shoppingItems = [
    ShoppingItem('Tortillas de maíz', false),
    ShoppingItem('Limones', false),
    ShoppingItem('Queso panela', true),
  ];
  final List<Recipe> _recipes = [
    Recipe(
      'Tostadas de aguacate',
      '15 min',
      'Fácil',
      '🥑',
      const Color(0xFFE5F0DD),
      '3 de 4 ingredientes',
    ),
    Recipe(
      'Ensalada verde',
      '20 min',
      'Fácil',
      '🥗',
      const Color(0xFFE4EFE8),
      '4 de 6 ingredientes',
    ),
    Recipe(
      'Pasta cremosa',
      '25 min',
      'Media',
      '🍝',
      const Color(0xFFF5E9D7),
      '2 de 5 ingredientes',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initializeServices() async {
    if (!FirebaseConfig.isConfigured) {
      if (mounted) {
        setState(() {
          _startupError = 'FIREBASE_NOT_CONFIGURED';
          _isReady = true;
        });
      }
      return;
    }

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _auth = FirebaseAuth.instance;
      _firestore = FirebaseFirestore.instance;

      if (FirebaseConfig.useEmulators) {
        final authHost = FirebaseConfig.authEmulatorHost;
        final firestoreHost = FirebaseConfig.firestoreEmulatorHost;
        if (authHost.isEmpty || firestoreHost.isEmpty) {
          throw StateError(
            'Define FIREBASE_AUTH_EMULATOR_HOST y FIRESTORE_EMULATOR_HOST.',
          );
        }
        await _auth!.useAuthEmulator(authHost, 9099);
        _firestore!.useFirestoreEmulator(
          firestoreHost,
          FirebaseConfig.firestoreEmulatorPort,
        );
      }

      _authSubscription = _auth!.authStateChanges().listen(
        (user) {
          if (!mounted) return;
          final account = user == null
              ? null
              : DemoAccount(
                  uid: user.uid,
                  name: user.displayName ?? user.email ?? 'Usuario',
                  email: user.email ?? '',
                  role: 'Usuario',
                );
          final accountChanged = _currentAccount?.uid != account?.uid;
          setState(() {
            if (accountChanged) {
              _messages.clear();
              _pantryItems.clear();
            }
            _currentAccount = account;
            if (user == null) _selectedIndex = 0;
          });
          if (user != null && accountChanged) {
            unawaited(_restoreLocalUserData(user.uid));
          }
        },
        onError: (Object error) {
          if (mounted) {
            setState(() => _startupError = 'Error de autenticación: $error');
          }
        },
      );

      if (mounted) setState(() => _isReady = true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _startupError = 'No se pudo conectar con Firebase: $error';
          _isReady = true;
        });
      }
    }
  }

  Future<void> _restoreLocalUserData(String uid) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedMessages = preferences.getString(localMessagesStorageKey(uid));
      final savedPantry = preferences.getString(pantryStorageKey(uid));
      final legacyScannedPantry = preferences.getString(
        scannedPantryStorageKey(uid),
      );
      final messages = savedMessages == null
          ? <ChatMessage>[]
          : ((jsonDecode(savedMessages) as Map<String, dynamic>)['messages']
                    as List<dynamic>)
                .map(
                  (item) => ChatMessage.fromJson(item as Map<String, dynamic>),
                )
                .toList();
      final pantryItems = savedPantry == null
          ? <PantryItem>[]
          : (jsonDecode(savedPantry) as List<dynamic>)
                .map(
                  (item) => PantryItem.fromJson(item as Map<String, dynamic>),
                )
                .toList();
      if (legacyScannedPantry != null) {
        final legacyItems = (jsonDecode(legacyScannedPantry) as List<dynamic>)
            .map((item) => PantryItem.fromJson(item as Map<String, dynamic>));
        for (final item in legacyItems) {
          if (!pantryItems.any(
            (savedItem) =>
                item.barcode != null && savedItem.barcode == item.barcode,
          )) {
            pantryItems.add(item);
          }
        }
      }
      if (!mounted || _currentAccount?.uid != uid) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(messages);
        _pantryItems
          ..clear()
          ..addAll(pantryItems);
      });
    } catch (error) {
      if (mounted && _currentAccount?.uid == uid) {
        _showMessage(
          'No se pudieron cargar los datos locales de la cuenta: $error',
        );
      }
    }
  }

  Future<void> _persistLocalMessages(
    String uid,
    List<ChatMessage> messages,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      localMessagesStorageKey(uid),
      jsonEncode({
        'messages': messages.map((message) => message.toJson()).toList(),
      }),
    );
    if (!saved) {
      throw StateError('El almacenamiento local rechazó los cambios.');
    }
  }

  Future<void> _login(String email, String password) async {
    await _auth!.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> _register(String name, String email, String password) async {
    final credential = await _auth!.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await credential.user?.updateDisplayName(name.trim());
  }

  void _showMessage(String message) {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _sendMessage({
    required String sender,
    required String role,
    required String text,
    String? attachmentName,
  }) async {
    final uid = _currentAccount?.uid;
    if (uid == null) {
      _showMessage('Inicia sesión para guardar el mensaje.');
      return false;
    }
    if (!canSubmitMessage(text, hasAttachment: attachmentName != null)) {
      _showMessage('Escribe un mensaje o adjunta un archivo.');
      return false;
    }
    final updatedMessages = List<ChatMessage>.of(_messages)
      ..add(
        ChatMessage(
          sender: sender,
          role: role,
          text: text.trim(),
          sentAt: DateTime.now(),
          attachmentName: attachmentName,
        ),
      );
    try {
      await _persistLocalMessages(uid, updatedMessages);
      if (!mounted) return true;
      setState(() {
        _messages
          ..clear()
          ..addAll(updatedMessages);
      });
      _showMessage('Mensaje enviado.');
      return true;
    } catch (error) {
      _showMessage('No se pudo guardar el mensaje localmente: $error');
      return false;
    }
  }

  Future<void> _clearMessages() async {
    final uid = _currentAccount?.uid;
    if (uid == null) {
      _showMessage('Inicia sesión para limpiar el historial.');
      return;
    }
    try {
      await _persistLocalMessages(uid, []);
      if (!mounted) return;
      setState(_messages.clear);
      _showMessage('Historial limpiado.');
    } catch (error) {
      _showMessage('No se pudo guardar el cambio local: $error');
    }
  }

  Future<void> _addPantryItem() async {
    final account = _currentAccount;
    if (account == null) {
      _showMessage('Inicia sesión para agregar un alimento.');
      return;
    }
    final item = await _askForName('Agregar alimento');
    if (item == null || !mounted || _currentAccount?.uid != account.uid) return;
    final updatedItems = List<PantryItem>.of(_pantryItems)
      ..insert(0, PantryItem(item, '1 pieza', 'Recién agregado', '🥕', false));
    try {
      await _persistUserPantryItems(account.uid, updatedItems);
    } catch (error) {
      _showMessage('No se pudo guardar el alimento localmente: $error');
      return;
    }
    if (!mounted || _currentAccount?.uid != account.uid) return;
    setState(() {
      _pantryItems
        ..clear()
        ..addAll(updatedItems);
    });
    _showMessage('Alimento agregado y guardado en este dispositivo.');
  }

  Future<void> _scanPantryItem() async {
    final routeContext = _navigatorKey.currentContext;
    final account = _currentAccount;
    if (routeContext == null || account == null) {
      _showMessage('Inicia sesión para registrar un alimento.');
      return;
    }

    String? rawBarcode;
    try {
      rawBarcode = await Navigator.of(routeContext).push<String>(
        MaterialPageRoute<String>(builder: (_) => const BarcodeScannerPage()),
      );
    } catch (error) {
      _showMessage('No se pudo abrir el escáner: $error');
      return;
    }
    if (!mounted || rawBarcode == null) return;

    final barcode = normalizeFoodBarcode(rawBarcode);
    if (barcode == null) {
      _showMessage('El código leído no es un código de producto compatible.');
      return;
    }
    if (_pantryItems.any((item) => item.barcode == barcode)) {
      _showMessage('Ese código ya está registrado en tu despensa.');
      return;
    }

    final name = await _askForName('Nombre del alimento');
    if (name == null || !mounted || _currentAccount?.uid != account.uid) return;

    final item = PantryItem(
      name,
      '1 pieza',
      'Sin fecha de caducidad',
      '📦',
      false,
      barcode: barcode,
    );
    final updatedItems = List<PantryItem>.of(_pantryItems)..insert(0, item);
    try {
      await _persistUserPantryItems(account.uid, updatedItems);
    } catch (error) {
      _showMessage('No se pudo guardar el alimento escaneado: $error');
      return;
    }
    if (!mounted || _currentAccount?.uid != account.uid) return;
    setState(() {
      _pantryItems
        ..clear()
        ..addAll(updatedItems);
    });
    _showMessage('Alimento escaneado y guardado en este dispositivo.');
  }

  Future<void> _persistUserPantryItems(
    String uid,
    List<PantryItem> items,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      pantryStorageKey(uid),
      jsonEncode(
        items
            .where((item) => !item.isSample)
            .map((item) => item.toJson())
            .toList(),
      ),
    );
    if (!saved) {
      throw StateError('El almacenamiento local rechazó los cambios.');
    }
  }

  Future<void> _addShoppingItem() async {
    final item = await _askForName('Agregar a la lista');
    if (item == null || !mounted) return;
    setState(() => _shoppingItems.add(ShoppingItem(item, false)));
  }

  Future<String?> _askForName(String title) async {
    var enteredValue = '';
    final value = await showDialog<String>(
      context: _navigatorKey.currentContext!,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Escribe el nombre'),
          onChanged: (value) => enteredValue = value,
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, enteredValue.trim()),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty) return null;
    return value;
  }

  void _selectTab(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SmartPantry',
      navigatorKey: _navigatorKey,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _green,
          primary: _green,
          surface: Colors.white,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: _background,
          foregroundColor: _ink,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: !_isReady
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _startupError != null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _startupError == 'FIREBASE_NOT_CONFIGURED'
                            ? Icons.cloud_off_outlined
                            : Icons.error_outline,
                        color: _green,
                        size: 44,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _startupError == 'FIREBASE_NOT_CONFIGURED'
                            ? 'Configura Firebase para continuar'
                            : _startupError!,
                        textAlign: TextAlign.center,
                      ),
                      if (_startupError == 'FIREBASE_NOT_CONFIGURED') ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Completa firebase_config.json con la configuración de tu proyecto y ejecuta la app con --dart-define-from-file=firebase_config.json. '
                          'Consulta los pasos de instalación en README.md.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (_startupError != 'FIREBASE_NOT_CONFIGURED')
                        FilledButton(
                          onPressed: () => setState(() {
                            _startupError = null;
                            _isReady = false;
                            _initializeServices();
                          }),
                          child: const Text('Reintentar'),
                        ),
                    ],
                  ),
                ),
              ),
            )
          : _currentAccount == null
          ? AuthPage(onLogin: _login, onRegister: _register)
          : _buildWorkspace(),
    );
  }

  Widget _buildWorkspace() {
    final account = _currentAccount!;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentWidth = constraints.maxWidth > 1120
                ? 1120.0
                : constraints.maxWidth;
            return Center(
              child: SizedBox(
                width: contentWidth,
                child: IndexedStack(
                  index: _selectedIndex,
                  children: [
                    _HomePage(
                      pantryItems: _pantryItems,
                      recipes: _recipes,
                      onOpenPantry: () => _selectTab(1),
                      onOpenRecipes: () => _selectTab(2),
                      account: account,
                      onLogout: () async {
                        await _auth!.signOut();
                      },
                    ),
                    _PantryPage(
                      items: _pantryItems,
                      onAdd: _addPantryItem,
                      onScan: _scanPantryItem,
                    ),
                    _RecipesPage(recipes: _recipes),
                    _ShoppingPage(
                      items: _shoppingItems,
                      onAdd: _addShoppingItem,
                      onToggle: (index) => setState(() {
                        _shoppingItems[index].isChecked =
                            !_shoppingItems[index].isChecked;
                      }),
                    ),
                    _OperationsPage(
                      account: account,
                      firestore: _firestore!,
                      messages: _messages,
                      onSendMessage: _sendMessage,
                      onClearMessages: _clearMessages,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        backgroundColor: Colors.white,
        indicatorColor: _lightGreen,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_rounded),
            label: 'Despensa',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_rounded),
            label: 'Recetas',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_basket_outlined),
            label: 'Compras',
          ),
          NavigationDestination(
            icon: Icon(Icons.support_agent_rounded),
            label: 'Soporte',
          ),
        ],
      ),
    );
  }
}

class DemoAccount {
  const DemoAccount({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
  });

  final String uid;
  final String name;
  final String email;
  final String role;
}

class Incident {
  Incident({
    required this.id,
    required this.equipment,
    required this.description,
    required this.priority,
    this.ownerUid = '',
    this.documentId,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.status = 'Abierto',
  }) : createdAt = createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
       updatedAt = updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  final String id;
  final String equipment;
  final String description;
  final String priority;
  final String ownerUid;
  final String? documentId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String status;

  factory Incident.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;
    return Incident(
      id: data['codigo'] as String,
      equipment: data['equipo'] as String,
      description: data['descripcion'] as String,
      priority: data['prioridad'] as String,
      status: data['estado'] as String,
      ownerUid: data['creadoPor'] as String,
      documentId: document.id,
      createdAt: (data['creadoEn'] as Timestamp).toDate(),
      updatedAt: (data['actualizadoEn'] as Timestamp).toDate(),
    );
  }

  Map<String, Object?> toFirestore({required String ownerUid}) => {
    'codigo': id,
    'equipo': equipment,
    'descripcion': description,
    'prioridad': priority,
    'estado': status,
    'creadoPor': ownerUid,
    'creadoEn': Timestamp.fromDate(createdAt),
    'actualizadoEn': Timestamp.fromDate(updatedAt),
  };
}

class ChatMessage {
  const ChatMessage({
    required this.sender,
    required this.role,
    required this.text,
    required this.sentAt,
    this.attachmentName,
  });

  final String sender;
  final String role;
  final String text;
  final DateTime sentAt;
  final String? attachmentName;

  Map<String, dynamic> toJson() => {
    'sender': sender,
    'role': role,
    'text': text,
    'sentAt': sentAt.toIso8601String(),
    'attachmentName': attachmentName,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    sender: json['sender'] as String,
    role: json['role'] as String,
    text: json['text'] as String,
    sentAt: DateTime.parse(json['sentAt'] as String),
    attachmentName: json['attachmentName'] as String?,
  );
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onLogin, required this.onRegister});

  final Future<void> Function(String email, String password) onLogin;
  final Future<void> Function(String name, String email, String password)
  onRegister;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isRegistering = false;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });
    try {
      if (_isRegistering) {
        await widget.onRegister(
          _nameController.text,
          _emailController.text,
          _passwordController.text,
        );
      } else {
        await widget.onLogin(_emailController.text, _passwordController.text);
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage = switch (error.code) {
            'invalid-credential' ||
            'wrong-password' ||
            'user-not-found' => 'Correo o contraseña incorrectos.',
            'email-already-in-use' => 'Ese correo ya tiene una cuenta.',
            'weak-password' =>
              'La contraseña debe tener al menos 6 caracteres.',
            'invalid-email' => 'El correo no tiene un formato válido.',
            'too-many-requests' =>
              'Demasiados intentos. Espera un momento y vuelve a probar.',
            'network-request-failed' => 'No hay conexión con Firebase. Comprueba internet e intenta otra vez.',
            _ =>
              error.message ?? 'Firebase rechazó la operación (${error.code}).',
          },
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Error de autenticación: $error');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.eco_rounded, color: _green, size: 46),
                  const SizedBox(height: 8),
                  const Text(
                    'smartpantry',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _green,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _isRegistering ? 'Crear cuenta' : 'Inicia sesión',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _isRegistering
                        ? 'Regístrate para administrar tus alimentos y reportes.'
                        : 'Accede a tu despensa y al centro de atención.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted),
                  ),
                  const SizedBox(height: 23),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        if (_isRegistering) ...[
                          TextFormField(
                            key: const ValueKey('auth-name'),
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nombre',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Escribe tu nombre.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          key: const ValueKey('auth-email'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (value) {
                            return validateEmailAddress(value);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey('auth-password'),
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) {
                            return validatePassword(value);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    key: const ValueKey('auth-submit'),
                    onPressed: _isSubmitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _isRegistering ? 'Crear cuenta' : 'Iniciar sesión',
                          ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() {
                      _isRegistering = !_isRegistering;
                      _errorMessage = null;
                    }),
                    child: Text(
                      _isRegistering
                          ? '¿Ya tienes cuenta? Inicia sesión'
                          : '¿No tienes cuenta? Regístrate',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Autenticación administrada por Firebase Authentication. '
                    'Cada sesión solo puede consultar y modificar sus propias incidencias.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _devices = [
  (name: 'Dispositivo 1 • Administrador', role: 'Administrador'),
  (name: 'Dispositivo 2 • Agente', role: 'Agente'),
  (name: 'Dispositivo 3 • Usuario 1', role: 'Usuario'),
  (name: 'Dispositivo 4 • Usuario 2', role: 'Usuario'),
];

class _IncidentFormDialog extends StatefulWidget {
  const _IncidentFormDialog({this.incident});

  final Incident? incident;

  @override
  State<_IncidentFormDialog> createState() => _IncidentFormDialogState();
}

class _IncidentFormDialogState extends State<_IncidentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _idController;
  late final TextEditingController _equipmentController;
  late final TextEditingController _descriptionController;
  late String _priority;
  late String _status;

  @override
  void initState() {
    super.initState();
    final incident = widget.incident;
    _idController = TextEditingController(text: incident?.id ?? '');
    _equipmentController = TextEditingController(
      text: incident?.equipment ?? '',
    );
    _descriptionController = TextEditingController(
      text: incident?.description ?? '',
    );
    _priority = incident?.priority ?? 'Media';
    _status = incident?.status ?? 'Abierto';
  }

  @override
  void dispose() {
    _idController.dispose();
    _equipmentController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.incident == null ? 'Nuevo reporte' : 'Editar reporte'),
      content: SizedBox(
        width: _dialogContentWidth(context, 420),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const ValueKey('incident-id'),
                  controller: _idController,
                  decoration: const InputDecoration(
                    labelText: 'ID (ej. REP001)',
                  ),
                  validator: _requiredValidator,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const ValueKey('incident-equipment'),
                  controller: _equipmentController,
                  decoration: const InputDecoration(labelText: 'Equipo'),
                  validator: _requiredValidator,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const ValueKey('incident-description'),
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                  validator: _requiredValidator,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const ValueKey('incident-priority'),
                  initialValue: _priority,
                  decoration: const InputDecoration(labelText: 'Prioridad'),
                  items: const ['Baja', 'Media', 'Alta']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _priority = value);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: const ValueKey('incident-status'),
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: const ['Abierto', 'En atención', 'Resuelto']
                      .map(
                        (value) =>
                            DropdownMenuItem(value: value, child: Text(value)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _status = value);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              Incident(
                id: _idController.text.trim(),
                equipment: _equipmentController.text.trim(),
                description: _descriptionController.text.trim(),
                priority: _priority,
                status: _status,
              ),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _OperationsPage extends StatefulWidget {
  const _OperationsPage({
    required this.account,
    required this.firestore,
    required this.messages,
    required this.onSendMessage,
    required this.onClearMessages,
  });

  final DemoAccount account;
  final FirebaseFirestore firestore;
  final List<ChatMessage> messages;
  final Future<bool> Function({
    required String sender,
    required String role,
    required String text,
    String? attachmentName,
  })
  onSendMessage;
  final Future<void> Function() onClearMessages;

  @override
  State<_OperationsPage> createState() => _OperationsPageState();
}

class _OperationsPageState extends State<_OperationsPage> {
  int _section = 0;
  int _selectedDevice = 0;
  String _incidentQuery = '';
  String? _attachmentName;
  List<Incident> _loadedIncidents = [];
  final Map<String, String> _securityResults = {};
  final Map<String, _BlackBoxResult> _blackBoxResults = {};
  bool _blackBoxResultsLoading = true;
  final _messageController = TextEditingController();
  final _foreignDocumentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadBlackBoxResults();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _foreignDocumentController.dispose();
    super.dispose();
  }

  String get _blackBoxStorageKey => 'black_box_results_${widget.account.uid}';

  Future<void> _loadBlackBoxResults() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString(_blackBoxStorageKey);
      if (stored != null) {
        final decoded = jsonDecode(stored) as Map<String, dynamic>;
        _blackBoxResults.addAll(
          decoded.map(
            (id, value) => MapEntry(
              id,
              _BlackBoxResult.fromJson(value as Map<String, dynamic>),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo cargar la matriz de pruebas: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _blackBoxResultsLoading = false);
    }
  }

  Future<void> _recordBlackBoxResult(_PracticeTest requirement) async {
    final previous = _blackBoxResults[requirement.id];
    final result = await showDialog<_BlackBoxResult>(
      context: context,
      builder: (context) =>
          _BlackBoxResultDialog(requirement: requirement, previous: previous),
    );
    if (result == null || !mounted) return;

    final updatedResults = Map<String, _BlackBoxResult>.of(_blackBoxResults)
      ..[requirement.id] = result;
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        _blackBoxStorageKey,
        jsonEncode(
          updatedResults.map((id, value) => MapEntry(id, value.toJson())),
        ),
      );
      if (!saved) {
        throw StateError('El almacenamiento local rechazó los resultados.');
      }
      if (!mounted) return;
      setState(() {
        _blackBoxResults
          ..clear()
          ..addAll(updatedResults);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Resultado de prueba guardado.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar el resultado: $error')),
        );
      }
    }
  }

  Future<void> _copyBlackBoxReport() async {
    final report = StringBuffer()
      ..writeln('Matriz de pruebas de caja negra — SmartPantry')
      ..writeln('Cuenta: ${widget.account.email}')
      ..writeln('UID: ${widget.account.uid}')
      ..writeln('Fecha de exportación: ${DateTime.now().toIso8601String()}')
      ..writeln();
    for (final requirement in _blackBoxRequirements) {
      final result = _blackBoxResults[requirement.id];
      report
        ..writeln('${requirement.id} | ${requirement.title}')
        ..writeln('Categoría: ${requirement.category}')
        ..writeln('Criterio: ${requirement.acceptance}')
        ..writeln('Resultado: ${result?.status ?? 'Sin ejecutar'}')
        ..writeln('Observación: ${result?.observation ?? 'Sin registrar'}')
        ..writeln('Evidencia: ${result?.evidence ?? 'Sin registrar'}')
        ..writeln();
    }
    try {
      await Clipboard.setData(ClipboardData(text: report.toString()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Matriz copiada al portapapeles.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar la matriz: $error')),
        );
      }
    }
  }

  CollectionReference<Map<String, dynamic>> get _incidentsCollection =>
      widget.firestore.collection('incidencias');

  String _documentIdForCode(String code) =>
      incidentDocumentId(widget.account.uid, code);

  void _reportOperationError(String operation, Object error) {
    final message = error is FirebaseException
        ? switch (error.code) {
            'permission-denied' =>
              'Firestore denegó $operation por sus reglas de seguridad.',
            'unavailable' =>
              'Firebase no está disponible. No se confirmó $operation; comprueba la conexión.',
            'network-request-failed' =>
              'Sin conexión. No se confirmó $operation.',
            _ => 'Error en $operation: ${error.message ?? error.code}.',
          }
        : 'No se pudo completar $operation: $error';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveIncident(Incident incident) async {
    final saveError = validateIncidentSave(
      existing: _loadedIncidents.map(
        (item) => (code: item.id, documentId: item.documentId),
      ),
      code: incident.id,
      documentId: incident.documentId,
    );
    if (saveError != null) {
      if (incident.documentId != null &&
          saveError == 'El reporte ya no está en la lista de este usuario.') {
        _reportOperationError('la actualización', StateError(saveError));
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(saveError)));
      }
      return;
    }

    final original = incident.documentId == null
        ? null
        : _loadedIncidents.cast<Incident?>().firstWhere(
            (item) => item?.documentId == incident.documentId,
            orElse: () => null,
          );

    final documentId = incident.documentId ?? _documentIdForCode(incident.id);
    final reference = _incidentsCollection.doc(documentId);
    final data = incident.toFirestore(ownerUid: widget.account.uid);
    data['creadoEn'] = original == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(original.createdAt);
    data['actualizadoEn'] = FieldValue.serverTimestamp();

    try {
      await widget.firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(reference);
        if (original == null && snapshot.exists) {
          throw StateError('El identificador ya existe.');
        }
        if (original != null && !snapshot.exists) {
          throw StateError('El reporte ya fue eliminado.');
        }
        if (original == null) {
          transaction.set(reference, data);
        } else {
          transaction.update(reference, data);
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              original == null
                  ? 'Incidencia sincronizada.'
                  : 'Incidencia actualizada.',
            ),
          ),
        );
      }
    } catch (error) {
      _reportOperationError('el guardado de la incidencia', error);
    }
  }

  Future<void> _deleteIncident(Incident incident) async {
    try {
      await _incidentsCollection.doc(incident.documentId).delete();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Incidencia eliminada.')));
      }
    } catch (error) {
      _reportOperationError('la eliminación de la incidencia', error);
    }
  }

  Future<void> _testForeignRead() async {
    final documentId = _foreignDocumentController.text.trim();
    if (documentId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa el ID Firestore de la cuenta B.'),
        ),
      );
      return;
    }

    try {
      final document = await _incidentsCollection.doc(documentId).get();
      if (!mounted) return;
      final result = !document.exists
          ? 'No verificable: ese documento no existe.'
          : document.data()?['creadoPor'] == widget.account.uid
          ? 'No es ajena: el documento pertenece a esta cuenta.'
          : 'FALLÓ: Firestore permitió leer un documento ajeno.';
      setState(() => _securityResults['SEG-05'] = result);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _securityResults['SEG-05'] = error.code == 'permission-denied'
            ? 'Aprobada: Firestore rechazó la lectura ajena (permission-denied).'
            : 'No verificable: ${error.code} ${error.message ?? ''}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _securityResults['SEG-05'] = 'Error: $error');
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty || !mounted) return;
      setState(() => _attachmentName = files.single.name);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo seleccionar el archivo: $error')),
        );
      }
    }
  }

  Future<void> _send() async {
    if (!canSubmitMessage(
      _messageController.text,
      hasAttachment: _attachmentName != null,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe un mensaje o adjunta un archivo.'),
        ),
      );
      return;
    }
    final device = _devices[_selectedDevice];
    final sent = await widget.onSendMessage(
      sender: device.name,
      role: device.role,
      text: _messageController.text,
      attachmentName: _attachmentName,
    );
    if (!sent || !mounted) return;
    _messageController.clear();
    setState(() => _attachmentName = null);
  }

  Future<void> _openIncidentForm({Incident? incident}) async {
    final result = await showDialog<Incident>(
      context: context,
      builder: (context) => _IncidentFormDialog(incident: incident),
    );
    if (result == null || !mounted) return;
    await _saveIncident(
      Incident(
        id: result.id,
        equipment: result.equipment,
        description: result.description,
        priority: result.priority,
        status: result.status,
        ownerUid: widget.account.uid,
        documentId: incident?.documentId,
        createdAt: incident?.createdAt,
      ),
    );
  }

  Future<void> _confirmDelete(Incident incident) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar reporte'),
        content: Text(
          '¿Eliminar ${incident.id}? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _deleteIncident(incident);
  }

  @override
  Widget build(BuildContext context) {
    return _PageScaffold(
      title: 'Centro de atención',
      subtitle: 'Reportes, comunicación y pruebas de aceptación.',
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3DF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Text(
            'Firestore en tiempo real • Mismo proyecto en todos los dispositivos • '
            'Reglas: cada cuenta solo accede a sus propios documentos.',
            style: TextStyle(color: _green, fontSize: 12),
          ),
        ),
        const SizedBox(height: 8),
        SelectableText(
          'UID autenticado: ${widget.account.uid}',
          style: const TextStyle(color: _muted, fontSize: 11),
        ),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Reportes')),
            ButtonSegment(value: 1, label: Text('Mensajes')),
            ButtonSegment(value: 2, label: Text('BD y caja negra')),
            ButtonSegment(value: 3, label: Text('Seguridad')),
          ],
          selected: {_section},
          onSelectionChanged: (selection) =>
              setState(() => _section = selection.first),
        ),
        const SizedBox(height: 16),
        if (_section == 0) _buildIncidents(),
        if (_section == 1) _buildConversation(),
        if (_section == 2) _buildBlackBoxRequirements(),
        if (_section == 3) _buildSecurityTests(),
      ],
    );
  }

  Widget _buildIncidents() {
    final incidentsStream = _incidentsCollection
        .where('creadoPor', isEqualTo: widget.account.uid)
        .snapshots();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: incidentsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            children: [
              const Icon(Icons.cloud_off_outlined, color: Colors.red),
              const SizedBox(height: 8),
              Text(
                'No se pudieron consultar tus incidencias: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
              TextButton(
                onPressed: () => setState(() {}),
                child: const Text('Reintentar consulta'),
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final incidents =
            snapshot.data!.docs.map(Incident.fromDocument).toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _loadedIncidents = incidents;
        return _buildIncidentList(incidents);
      },
    );
  }

  Widget _buildIncidentList(List<Incident> incidents) {
    final query = _incidentQuery.trim().toLowerCase();
    final results = incidents.where((incident) {
      return incident.id.toLowerCase().contains(query) ||
          incident.equipment.toLowerCase().contains(query) ||
          incident.description.toLowerCase().contains(query);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('incident-search'),
          onChanged: (value) => setState(() => _incidentQuery = value),
          decoration: const InputDecoration(
            hintText: 'Buscar por ID, equipo o descripción',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _openIncidentForm(),
            icon: const Icon(Icons.add),
            label: const Text('Nueva incidencia'),
          ),
        ),
        const SizedBox(height: 10),
        if (results.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'No hay incidencias propias que coincidan con la búsqueda.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
            ),
          ),
        for (final incident in results)
          Card(
            key: ValueKey('incident-${incident.documentId}'),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${incident.id} • ${incident.equipment}',
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Chip(label: Text(incident.priority)),
                    ],
                  ),
                  Text(incident.description),
                  const SizedBox(height: 7),
                  SelectableText(
                    'Propietario UID: ${incident.ownerUid}',
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
                  SelectableText(
                    'ID Firestore: ${incident.documentId}',
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<String>(
                          value: incident.status,
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          items: const ['Abierto', 'En atención', 'Resuelto']
                              .map((status) {
                                return DropdownMenuItem(
                                  value: status,
                                  child: Text(status),
                                );
                              })
                              .toList(),
                          onChanged: (status) {
                            if (status != null && status != incident.status) {
                              _saveIncident(
                                Incident(
                                  id: incident.id,
                                  equipment: incident.equipment,
                                  description: incident.description,
                                  priority: incident.priority,
                                  status: status,
                                  ownerUid: incident.ownerUid,
                                  documentId: incident.documentId,
                                  createdAt: incident.createdAt,
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('edit-incident'),
                        tooltip: 'Editar incidencia',
                        onPressed: () => _openIncidentForm(incident: incident),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        key: const ValueKey('delete-incident'),
                        tooltip: 'Eliminar incidencia',
                        onPressed: () => _confirmDelete(incident),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildConversation() {
    final currentDevice = _devices[_selectedDevice];
    final messageCounts = {
      for (final device in _devices)
        device.name: widget.messages
            .where((message) => message.sender == device.name)
            .length,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Roles de referencia (simulados; no son sesiones reales)',
          style: TextStyle(color: _ink, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final device in _devices)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 9, color: _green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    device.name,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                Text(
                  '${messageCounts[device.name]} enviados',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          key: const ValueKey('chat-sender'),
          initialValue: _selectedDevice,
          decoration: const InputDecoration(
            labelText: 'Dispositivo emisor',
            prefixIcon: Icon(Icons.devices_other),
          ),
          items: [
            for (var index = 0; index < _devices.length; index++)
              DropdownMenuItem(value: index, child: Text(_devices[index].name)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _selectedDevice = value);
          },
        ),
        const SizedBox(height: 10),
        Text(
          currentDevice.role == 'Administrador' ||
                  currentDevice.role == 'Agente'
              ? 'Chat guardado solo en este dispositivo. Las incidencias usan sincronización en tiempo real.'
              : 'El chat es local. Las incidencias son privadas por UID y se sincronizan mediante Firestore.',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 140, maxHeight: 300),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: widget.messages.isEmpty
              ? const Center(
                  child: Text(
                    'Aún no hay mensajes.',
                    style: TextStyle(color: _muted),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: widget.messages.length,
                  itemBuilder: (context, index) {
                    final message = widget.messages[index];
                    final time = TimeOfDay.fromDateTime(message.sentAt)
                        .format(context);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${message.sender} • ${message.role}'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (message.text.isNotEmpty) Text(message.text),
                          if (message.attachmentName != null)
                            Text(
                              'Archivo local: ${message.attachmentName}',
                              style: const TextStyle(color: _green),
                            ),
                        ],
                      ),
                      trailing: Text(
                        time,
                        style: const TextStyle(fontSize: 11),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('chat-message'),
          controller: _messageController,
          maxLines: 3,
          minLines: 1,
          decoration: const InputDecoration(
            labelText: 'Escribe un mensaje',
            prefixIcon: Icon(Icons.chat_bubble_outline),
          ),
        ),
        if (_attachmentName != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.attach_file),
            title: Text(_attachmentName!),
            trailing: IconButton(
              tooltip: 'Quitar archivo',
              onPressed: () => setState(() => _attachmentName = null),
              icon: const Icon(Icons.close),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          children: [
            OutlinedButton.icon(
              onPressed: _pickAttachment,
              icon: const Icon(Icons.attach_file),
              label: const Text('Adjuntar archivo'),
            ),
            FilledButton.icon(
              key: const ValueKey('send-message'),
              onPressed: _send,
              icon: const Icon(Icons.send),
              label: const Text('Enviar'),
            ),
            TextButton.icon(
              onPressed: widget.messages.isEmpty
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Limpiar historial'),
                          content: const Text(
                            '¿Eliminar todos los mensajes guardados?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancelar'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Limpiar'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) await widget.onClearMessages();
                    },
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Limpiar historial'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBlackBoxRequirements() {
    final completed = _blackBoxResults.length;
    final passed = _blackBoxResults.values
        .where((result) => result.status == 'Aprobada')
        .length;
    final failed = _blackBoxResults.values
        .where((result) => result.status == 'Fallida')
        .length;
    final notVerifiable = _blackBoxResults.values
        .where((result) => result.status == 'No verificable')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Práctica 8 — evaluación de calidad (caja negra)',
          style: TextStyle(
            color: _ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Evalúa el comportamiento observable sin asumir resultados. Registra el resultado real y una evidencia por requisito; los registros quedan guardados en este navegador para la cuenta autenticada.',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$completed/${_blackBoxRequirements.length} evaluados  •  '
                  '$passed aprobados  •  $failed fallidos  •  '
                  '$notVerifiable no verificables',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: completed / _blackBoxRequirements.length,
                  color: _green,
                  backgroundColor: _lightGreen,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _blackBoxResultsLoading
                      ? null
                      : _copyBlackBoxReport,
                  icon: const Icon(Icons.copy_all_outlined),
                  label: const Text('Copiar informe de resultados'),
                ),
              ],
            ),
          ),
        ),
        if (_blackBoxResultsLoading)
          const Center(child: CircularProgressIndicator())
        else
          for (final requirement in _blackBoxRequirements)
            _blackBoxRequirementCard(requirement),
        const SizedBox(height: 18),
        const Text(
          'Práctica 9 — sincronización de base de datos',
          style: TextStyle(
            color: _ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'La política privada de la Práctica 10 limita cada cuenta a sus documentos; por eso DB-03 y DB-05 se esperan denegados, no compartidos. Las pruebas entre dos dispositivos requieren ejecutarse con cuentas reales.',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 8),
        for (final item in _databaseTests) _testCaseTile(item),
      ],
    );
  }

  Widget _blackBoxRequirementCard(_PracticeTest requirement) {
    final result = _blackBoxResults[requirement.id];
    final color = switch (result?.status) {
      'Aprobada' => _green,
      'Fallida' => Colors.red.shade700,
      'No verificable' => Colors.orange.shade800,
      _ => _muted,
    };
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${requirement.id} • ${requirement.title}',
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  result?.status ?? 'Sin ejecutar',
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              requirement.category,
              style: const TextStyle(color: _green, fontSize: 12),
            ),
            const SizedBox(height: 10),
            _requirementDetail('Entrada', requirement.inputs),
            _requirementDetail('Restricciones', requirement.restrictions),
            _requirementDetail('Salida esperada', requirement.outputs),
            _requirementDetail('Criterio medible', requirement.acceptance),
            if (requirement.note != null)
              _requirementDetail('Limitación', requirement.note!),
            if (result != null) ...[
              const Divider(),
              _requirementDetail('Resultado observado', result.observation),
              _requirementDetail(
                'Evidencia',
                result.evidence.isEmpty ? 'No adjunta' : result.evidence,
              ),
              _requirementDetail(
                'Fecha de ejecución',
                result.executedAt.toLocal().toString(),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _recordBlackBoxResult(requirement),
                icon: const Icon(Icons.fact_check_outlined),
                label: Text(
                  result == null ? 'Registrar prueba' : 'Editar resultado',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _requirementDetail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: _ink, fontSize: 12, height: 1.35),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityTests() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Práctica 10 — autenticación y reglas de acceso',
          style: TextStyle(
            color: _ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Proyecto: ${FirebaseConfig.projectId}\n'
          'Usuario autenticado A: ${widget.account.email}\n'
          'UID A: ${widget.account.uid}',
          style: const TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('foreign-document-id'),
          controller: _foreignDocumentController,
          decoration: const InputDecoration(
            labelText: 'ID Firestore de una incidencia de B',
            helperText:
                'Cópialo desde la tarjeta de incidencia de la cuenta B.',
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _testForeignRead,
          icon: const Icon(Icons.security),
          label: const Text('Probar lectura de documento ajeno (SEG-05)'),
        ),
        const SizedBox(height: 8),
        for (final item in _securityTests)
          _testCaseTile(item, result: _securityResults[item.id]),
        const SizedBox(height: 10),
        const Text(
          'SEG-04, SEG-06, SEG-07, SEG-09 y SEG-10 se validan con las pruebas automatizadas de firestore.rules en el emulador. Las reglas se ejecutan en el servidor; ocultar botones no autoriza operaciones.',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _testCaseTile(_PracticeTest item, {String? result}) {
    final status = result ?? item.initialStatus;
    return Card(
      color: Colors.white,
      child: ListTile(
        title: Text(
          '${item.id} • ${item.title}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text('${item.expected}\nEvidencia/resultado: $status'),
        isThreeLine: true,
        trailing: Icon(
          result?.startsWith('Aprobada') == true
              ? Icons.check_circle_outline
              : Icons.pending_outlined,
          color: result?.startsWith('Aprobada') == true ? _green : _muted,
        ),
      ),
    );
  }
}

class _BlackBoxResult {
  const _BlackBoxResult({
    required this.status,
    required this.observation,
    required this.evidence,
    required this.executedAt,
  });

  final String status;
  final String observation;
  final String evidence;
  final DateTime executedAt;

  Map<String, Object> toJson() => {
    'status': status,
    'observation': observation,
    'evidence': evidence,
    'executedAt': executedAt.toIso8601String(),
  };

  factory _BlackBoxResult.fromJson(Map<String, dynamic> json) =>
      _BlackBoxResult(
        status: json['status'] as String,
        observation: json['observation'] as String,
        evidence: json['evidence'] as String? ?? '',
        executedAt: DateTime.parse(json['executedAt'] as String),
      );
}

class _BlackBoxResultDialog extends StatefulWidget {
  const _BlackBoxResultDialog({required this.requirement, this.previous});

  final _PracticeTest requirement;
  final _BlackBoxResult? previous;

  @override
  State<_BlackBoxResultDialog> createState() => _BlackBoxResultDialogState();
}

class _BlackBoxResultDialogState extends State<_BlackBoxResultDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _observationController = TextEditingController(
    text: widget.previous?.observation ?? '',
  );
  late final _evidenceController = TextEditingController(
    text: widget.previous?.evidence ?? '',
  );
  late String _status = widget.previous?.status ?? 'Aprobada';

  @override
  void dispose() {
    _observationController.dispose();
    _evidenceController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _BlackBoxResult(
        status: _status,
        observation: _observationController.text.trim(),
        evidence: _evidenceController.text.trim(),
        executedAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.requirement.id} • Registrar resultado'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.requirement.acceptance),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Resultado'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Aprobada',
                      child: Text('Aprobada'),
                    ),
                    DropdownMenuItem(value: 'Fallida', child: Text('Fallida')),
                    DropdownMenuItem(
                      value: 'No verificable',
                      child: Text('No verificable'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _status = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _observationController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Observación del resultado',
                    hintText: 'Describe lo que ocurrió al ejecutar el caso',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Registra lo observado o por qué no fue verificable.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _evidenceController,
                  decoration: InputDecoration(
                    labelText: _status == 'No verificable'
                        ? 'Evidencia o referencia (opcional)'
                        : 'Evidencia (obligatoria)',
                    hintText: 'Ej. captura-01.png, ID del documento o log',
                  ),
                  validator: (value) {
                    if (_status != 'No verificable' &&
                        (value == null || value.trim().isEmpty)) {
                      return 'Indica una referencia verificable de evidencia.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar resultado')),
      ],
    );
  }
}

String? _requiredValidator(String? value) => validateRequiredText(value);

class _PracticeTest {
  const _PracticeTest(
    this.id,
    this.title,
    this.expected, {
    this.category = 'Operación',
    this.inputs = 'Realizar la acción indicada por el requisito.',
    this.restrictions = 'Usar datos de prueba y una cuenta autenticada.',
    this.outputs = 'El sistema presenta el resultado correspondiente.',
    this.acceptance = 'El resultado observado coincide con el esperado.',
    this.note,
    this.initialStatus = 'Sin ejecutar',
  });

  final String id;
  final String title;
  final String expected;
  final String category;
  final String inputs;
  final String restrictions;
  final String outputs;
  final String acceptance;
  final String? note;
  final String initialStatus;
}

const _databaseTests = [
  _PracticeTest(
    'DB-01',
    'Conexión compartida',
    'Ambos clientes usan el mismo projectId y colección de Firestore.',
  ),
  _PracticeTest(
    'DB-02',
    'Escritura desde A',
    'La incidencia guardada por A queda en Firestore con creadoPor=UID A.',
  ),
  _PracticeTest(
    'DB-03',
    'Lectura cruzada desde B',
    'En esta política privada Firestore deniega leer incidencias de A.',
    initialStatus: 'Restringida por la política privada SEG-05.',
  ),
  _PracticeTest(
    'DB-04',
    'Escritura desde B',
    'La incidencia de B queda almacenada con su propio UID.',
  ),
  _PracticeTest(
    'DB-05',
    'Lectura cruzada desde A',
    'En esta política privada Firestore deniega leer incidencias de B.',
    initialStatus: 'Restringida por la política privada SEG-05.',
  ),
  _PracticeTest(
    'DB-06',
    'Actualización visible',
    'Cambios propios se reflejan desde el stream en tiempo real.',
  ),
  _PracticeTest(
    'DB-07',
    'Edición concurrente',
    'Transacciones serializan las ediciones; validar el resultado en dos sesiones.',
  ),
  _PracticeTest(
    'DB-08',
    'Persistencia',
    'Firestore conserva los documentos tras cerrar y reabrir la app.',
  ),
  _PracticeTest(
    'DB-09',
    'Pérdida de conexión',
    'No se muestra confirmación de guardado hasta que la escritura se confirma.',
  ),
];

const _blackBoxRequirements = [
  _PracticeTest(
    'RQ01',
    'Alta de incidencia',
    'Guardar un registro válido con código, equipo, descripción y prioridad.',
    inputs: 'ID REP001, equipo, descripción y prioridad elegida.',
    restrictions: 'ID, equipo y descripción no vacíos; ID único por cuenta.',
    outputs: 'Confirmación de guardado y registro visible con UID propietario.',
    acceptance: 'El nuevo registro aparece en la lista y Firestore dentro de 5 segundos con creadoPor igual al UID de sesión.',
    note: 'Requiere Firebase configurado y conexión activa.',
  ),
  _PracticeTest(
    'RQ02',
    'Búsqueda dinámica',
    'Filtrar resultados propios por código, equipo o descripción.',
    inputs: 'Texto parcial del ID, nombre del equipo o descripción.',
    restrictions: 'La consulta no distingue mayúsculas y minúsculas.',
    outputs: 'La lista se filtra mientras se escribe; cero coincidencias muestra estado vacío.',
    acceptance: 'Para cada uno de los tres campos aparecen solo las coincidencias propias después de cada cambio de texto, sin enviar el formulario.',
  ),
  _PracticeTest(
    'RQ03',
    'Actualización',
    'La prioridad y el estado actualizados se conservan en Firestore.',
    inputs: 'Incidencia propia existente y cambio de prioridad o estado.',
    restrictions:
        'No se permite cambiar el propietario ni editar documentos ajenos.',
    outputs: 'Confirmación solo después de completar la escritura.',
    acceptance: 'Al volver a consultar el documento, los campos editados coinciden exactamente con los valores guardados.',
    note: 'Requiere Firestore configurado.',
  ),
  _PracticeTest(
    'RQ04',
    'Eliminación',
    'La eliminación confirmada quita la incidencia propia.',
    inputs: 'Seleccionar una incidencia y confirmar o cancelar el diálogo.',
    restrictions:
        'La eliminación de datos ajenos debe ser denegada por Firestore.',
    outputs: 'Confirmación al borrar; al cancelar no cambia la lista.',
    acceptance: 'Tras confirmar, el documento ya no existe y desaparece de la lista en 5 segundos; cancelar mantiene el registro.',
    note: 'Requiere Firestore configurado.',
  ),
  _PracticeTest(
    'RQ05',
    'Campos requeridos',
    'El formulario rechaza código, equipo o descripción vacíos.',
    category: 'Validación',
    inputs: 'Formulario de incidencia con cada campo requerido vacío, por separado.',
    restrictions: 'Los espacios en blanco cuentan como valor vacío.',
    outputs:
        'Mensaje de validación junto al campo y no se escribe un documento.',
    acceptance: 'Las tres entradas inválidas se rechazan y el total de documentos Firestore no aumenta.',
  ),
  _PracticeTest(
    'RQ06',
    'Formato de correo',
    'El formulario rechaza un correo con formato incorrecto.',
    category: 'Validación',
    inputs: 'Correo sin formato válido en inicio de sesión o registro.',
    restrictions: 'El correo debe incluir usuario, @ y dominio.',
    outputs: 'Mensaje de formato inválido; no se envía la solicitud de autenticación.',
    acceptance: 'Un correo mal formado queda en el formulario y no crea ni inicia una sesión.',
  ),
  _PracticeTest(
    'RQ07',
    'Contraseña',
    'El formulario exige al menos seis caracteres.',
    category: 'Validación',
    inputs: 'Contraseñas de 5 y 6 caracteres durante el registro.',
    restrictions: 'Longitud mínima: 6 caracteres.',
    outputs: 'Cinco caracteres son rechazados; seis pueden continuar al envío.',
    acceptance: 'El formulario rechaza 5 caracteres y acepta 6 para validar con Authentication.',
  ),
  _PracticeTest(
    'RQ08',
    'ID duplicado',
    'Una transacción evita sobrescribir el código propio existente.',
    category: 'Validación',
    inputs: 'Crear dos incidencias propias con el mismo ID.',
    restrictions: 'El identificador único no se puede reutilizar.',
    outputs: 'Se informa que el ID ya existe y el documento previo permanece intacto.',
    acceptance: 'La segunda operación no crea ni modifica documentos y los datos originales son idénticos.',
    note: 'Requiere Firestore configurado.',
  ),
  _PracticeTest(
    'RQ09',
    'Consistencia del propietario y fechas',
    'El propietario y la fecha de creación no cambian al actualizar.',
    category: 'Persistencia y consistencia',
    inputs:
        'Guardar una incidencia propia; actualizarla y consultar sus campos.',
    restrictions: 'creadoPor y creadoEn son inmutables tras el alta.',
    outputs:
        'actualizadoEn cambia; creadoPor y creadoEn conservan sus valores.',
    acceptance: 'Tras actualizar, creadoPor y creadoEn son idénticos a los valores previos; actualizadoEn es posterior.',
    note: 'Requiere Firestore configurado.',
  ),
  _PracticeTest(
    'RQ10',
    'Navegación autenticada',
    'Sin sesión se muestra el formulario de acceso y no se consulta Firestore.',
    category: 'Navegación y permisos',
    inputs:
        'Abrir la app sin sesión e iniciar sesión con credenciales válidas.',
    restrictions: 'La pantalla de incidencias requiere una sesión autenticada.',
    outputs:
        'Acceso muestra login; sesión válida abre las secciones de la app.',
    acceptance: 'Sin sesión no se puede abrir soporte; tras autenticarse se accede y al cerrar sesión vuelve el login.',
  ),
  _PracticeTest(
    'RQ11',
    'Identidad de usuario',
    'La sesión muestra el UID autenticado verificable.',
    category: 'Navegación y permisos',
    inputs: 'Iniciar sesión con una cuenta de Firebase.',
    restrictions: 'El UID se obtiene de la sesión, no de texto ingresado.',
    outputs: 'El panel de soporte muestra un UID seleccionable/copíable.',
    acceptance: 'El UID mostrado coincide carácter por carácter con Authentication en Firebase Console.',
    note: 'Requiere cuenta real de Firebase.',
  ),
  _PracticeTest(
    'RQ12',
    'Manejo de errores remotos',
    'Permisos denegados y desconexiones no producen mensajes de éxito.',
    category: 'Manejo de errores',
    inputs: 'Provocar permiso denegado y pérdida de red durante una escritura.',
    restrictions:
        'No se debe asumir éxito si Firestore no confirma la operación.',
    outputs: 'Mensaje claro de error y opción para corregir o reintentar.',
    acceptance: 'En ambos escenarios aparece un error explícito y no se muestra confirmación de guardado.',
    note:
        'Requiere Firebase y un entorno donde se pueda simular la desconexión.',
  ),
  _PracticeTest(
    'RQ13',
    'Persistencia tras recarga',
    'Las incidencias confirmadas se conservan tras cerrar y abrir la app.',
    category: 'Persistencia y consistencia',
    inputs: 'Crear una incidencia, recargar la página y buscar el mismo ID.',
    restrictions: 'Usar el mismo proyecto Firebase y la misma cuenta.',
    outputs: 'El registro vuelve a aparecer después de la autenticación.',
    acceptance: 'El documento y sus campos se recuperan sin cambios después de cerrar/recargar e iniciar sesión.',
    note: 'Requiere Hosting/Firebase configurado y conexión para volver a consultar.',
  ),
  _PracticeTest(
    'RQ14',
    'Permisos por propietario',
    'Solo el propietario puede leer, modificar o eliminar su incidencia.',
    category: 'Navegación y permisos',
    inputs:
        'Cuenta A consulta e intenta modificar o eliminar un documento de B.',
    restrictions: 'Las reglas Firestore deben aplicar el UID en el servidor.',
    outputs: 'Las operaciones sobre documentos propios se permiten; sobre ajenos se deniegan.',
    acceptance: 'A puede editar su documento; las lecturas/escrituras ajenas devuelven permission-denied y los datos de B no cambian.',
    note: 'Requiere dos cuentas y verificar la denegación en Firestore, no solo en la interfaz.',
  ),
];

const _securityTests = [
  _PracticeTest(
    'SEG-01',
    'Inicio válido',
    'Authentication acepta la cuenta de prueba.',
  ),
  _PracticeTest(
    'SEG-02',
    'Inicio inválido',
    'Authentication rechaza contraseña incorrecta.',
  ),
  _PracticeTest(
    'SEG-03',
    'Crear propia',
    'El documento tiene creadoPor igual al UID de sesión.',
  ),
  _PracticeTest(
    'SEG-04',
    'Suplantar UID',
    'Firestore rechaza crear usando un UID ajeno.',
  ),
  _PracticeTest(
    'SEG-05',
    'Leer ajena',
    'Firestore rechaza get/list de documentos ajenos.',
  ),
  _PracticeTest(
    'SEG-06',
    'Actualizar ajena',
    'Firestore rechaza actualizar un documento ajeno.',
  ),
  _PracticeTest(
    'SEG-07',
    'Eliminar ajena',
    'Firestore rechaza eliminar un documento ajeno.',
  ),
  _PracticeTest(
    'SEG-08',
    'Actualizar propia',
    'La cuenta puede actualizar su documento.',
  ),
  _PracticeTest(
    'SEG-09',
    'Cambiar propietario',
    'Firestore conserva creadoPor y rechaza su cambio.',
  ),
  _PracticeTest(
    'SEG-10',
    'Sin autenticación',
    'Firestore rechaza lectura y escritura anónimas.',
  ),
];

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.pantryItems,
    required this.recipes,
    required this.onOpenPantry,
    required this.onOpenRecipes,
    required this.account,
    required this.onLogout,
  });

  final List<PantryItem> pantryItems;
  final List<Recipe> recipes;
  final VoidCallback onOpenPantry;
  final VoidCallback onOpenRecipes;
  final DemoAccount account;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final expiringItems = pantryItems
        .where((item) => item.isExpiring)
        .take(2)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _BrandHeader(account: account, onLogout: onLogout),
        const SizedBox(height: 25),
        Text(
          '¡Hola, ${account.name}! 👋',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: _muted),
        ),
        const SizedBox(height: 5),
        Text(
          'Tu cocina, en orden.',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: _ink,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Aprovecha lo que ya tienes y cocina algo rico.',
          style: TextStyle(color: _muted),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                icon: Icons.kitchen_rounded,
                value: '${pantryItems.length}',
                label: 'alimentos en tu despensa',
                color: _lightGreen,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: _SummaryCard(
                icon: Icons.savings_outlined,
                value: '\$320',
                label: 'ahorrados este mes',
                color: Color(0xFFFFF0D8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 27),
        _SectionHeading(
          title: 'Por aprovechar',
          subtitle: 'Dales prioridad antes de que caduquen',
          actionLabel: 'Ver despensa',
          onAction: onOpenPantry,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8EB),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFF4E7CC)),
          ),
          child: Column(
            children: [
              for (var i = 0; i < expiringItems.length; i++) ...[
                _ExpiringRow(item: expiringItems[i]),
                if (i < expiringItems.length - 1)
                  const Divider(height: 18, color: Color(0xFFEFE3CC)),
              ],
              if (expiringItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('¡Todo fresco! No tienes alimentos por vencer.'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 27),
        _SectionHeading(
          title: 'Ideas para hoy',
          subtitle: 'Recetas con lo que tienes en casa',
          actionLabel: 'Ver todas',
          onAction: onOpenRecipes,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 222,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: recipes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) => SizedBox(
              width: 230,
              child: _RecipeCard(recipe: recipes[index]),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: _green,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pequeños cambios,\ngran diferencia 🌱',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Esta semana aprovechaste 4 alimentos.',
                      style: TextStyle(color: Color(0xFFDCE9DE), fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.eco_outlined,
                color: Color(0xFFDCE9DE),
                size: 34,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.account, required this.onLogout});

  final DemoAccount account;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _green,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(Icons.eco_rounded, color: Colors.white, size: 23),
        ),
        const SizedBox(width: 10),
        const Text(
          'smartpantry',
          style: TextStyle(
            color: _green,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        const Spacer(),
        IconButton(
          onPressed: () {},
          tooltip: 'Notificaciones',
          icon: const Icon(Icons.notifications_none_rounded, color: _ink),
        ),
        CircleAvatar(
          radius: 18,
          backgroundColor: const Color(0xFFEADFCF),
          child: Text(
            account.name.characters.first.toUpperCase(),
            style: const TextStyle(color: _green, fontWeight: FontWeight.bold),
          ),
        ),
        IconButton(
          onPressed: onLogout,
          tooltip: 'Cerrar sesión',
          icon: const Icon(Icons.logout_rounded, color: _ink),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 114,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: _green),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    label,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 10,
                      color: _muted,
                      height: 1.2,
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
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: _green,
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: Text(
            actionLabel,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ExpiringRow extends StatelessWidget {
  const _ExpiringRow({required this.item});

  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(item.emoji, style: const TextStyle(fontSize: 25)),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                item.quantity,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        const Icon(Icons.schedule_rounded, size: 14, color: Color(0xFFB77924)),
        const SizedBox(width: 4),
        Text(
          item.expiry,
          style: const TextStyle(
            color: Color(0xFF9B681F),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PantryPage extends StatelessWidget {
  const _PantryPage({
    required this.items,
    required this.onAdd,
    required this.onScan,
  });

  final List<PantryItem> items;
  final VoidCallback onAdd;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return _PageScaffold(
      title: 'Mi despensa',
      subtitle: 'Todo lo que tienes en casa, en un solo lugar.',
      action: Wrap(
        spacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: onScan,
            icon: const Icon(Icons.qr_code_scanner, size: 18),
            label: const Text('Escanear'),
          ),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Agregar'),
          ),
        ],
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _lightGreen,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.lightbulb_outline_rounded, color: _green),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  '${items.where((item) => item.isExpiring).length} alimentos están próximos a caducar. ¡Úsalos primero!',
                  style: const TextStyle(
                    color: _green,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 19),
        _FilterChips(),
        const SizedBox(height: 13),
        if (items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Text(
              'Tu despensa está vacía. Agrega o escanea un alimento para comenzar.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 14),
            ),
          )
        else
          for (final item in items) _PantryItemTile(item: item),
      ],
    );
  }
}

class _FilterChips extends StatefulWidget {
  @override
  State<_FilterChips> createState() => _FilterChipsState();
}

class _FilterChipsState extends State<_FilterChips> {
  int selected = 0;
  final filters = ['Todos', 'Por vencer', 'Verduras', 'Otros'];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => ChoiceChip(
          label: Text(filters[index]),
          selected: selected == index,
          onSelected: (_) => setState(() => selected = index),
          labelStyle: TextStyle(
            color: selected == index ? Colors.white : _muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          selectedColor: _green,
          backgroundColor: Colors.white,
          side: BorderSide.none,
          showCheckmark: false,
        ),
      ),
    );
  }
}

class _PantryItemTile extends StatelessWidget {
  const _PantryItemTile({required this.item});

  final PantryItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Text(item.emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.quantity,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                if (item.barcode != null)
                  Text(
                    'Código de barras: ${item.barcode}',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: item.isExpiring ? const Color(0xFFFFF2DC) : _lightGreen,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              item.expiry,
              style: TextStyle(
                color: item.isExpiring ? const Color(0xFF9B681F) : _green,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipesPage extends StatefulWidget {
  const _RecipesPage({required this.recipes});

  final List<Recipe> recipes;

  @override
  State<_RecipesPage> createState() => _RecipesPageState();
}

class _RecipesPageState extends State<_RecipesPage> {
  final _searchController = TextEditingController();
  String query = '';
  String _selectedFilter = 'Todas';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = query.trim().toLowerCase();
    final recipes = widget.recipes.where((recipe) {
      final durationMinutes = int.tryParse(recipe.duration.split(' ').first);
      final matchesQuery =
          normalizedQuery.isEmpty ||
          recipe.name.toLowerCase().contains(normalizedQuery) ||
          recipe.duration.toLowerCase().contains(normalizedQuery) ||
          recipe.difficulty.toLowerCase().contains(normalizedQuery) ||
          recipe.match.toLowerCase().contains(normalizedQuery);
      final matchesFilter = switch (_selectedFilter) {
        'Menos de 30 min' => durationMinutes != null && durationMinutes < 30,
        'Fácil' => recipe.difficulty == 'Fácil',
        _ => true,
      };
      return matchesQuery && matchesFilter;
    }).toList();
    return _PageScaffold(
      title: 'Recetas para ti',
      subtitle: 'Ideas ricas hechas con lo que ya tienes.',
      children: [
        TextField(
          key: const ValueKey('recipe-search'),
          controller: _searchController,
          onChanged: (value) => setState(() => query = value),
          decoration: const InputDecoration(
            hintText: 'Buscar una receta...',
            prefixIcon: Icon(Icons.search_rounded, color: _muted),
          ),
        ),
        const SizedBox(height: 15),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              const filters = ['Todas', 'Menos de 30 min', 'Fácil'];
              final filter = filters[index];
              return ChoiceChip(
                label: Text(filter),
                selected: _selectedFilter == filter,
                onSelected: (_) => setState(() => _selectedFilter = filter),
                selectedColor: _green,
                labelStyle: TextStyle(
                  color: _selectedFilter == filter ? Colors.white : _muted,
                  fontSize: 11,
                ),
                side: BorderSide.none,
              );
            },
          ),
        ),
        const SizedBox(height: 15),
        for (final recipe in recipes) ...[
          SizedBox(
            height: 222,
            child: _RecipeCard(recipe: recipe, horizontal: true),
          ),
          const SizedBox(height: 12),
        ],
        if (recipes.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 30),
            child: Center(
              child: Text('No encontramos recetas con ese nombre.'),
            ),
          ),
      ],
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, this.horizontal = false});

  final Recipe recipe;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
      ),
      clipBehavior: Clip.antiAlias,
      child: horizontal
          ? Row(
              children: [
                Expanded(flex: 4, child: _RecipeArtwork(recipe: recipe)),
                Expanded(flex: 6, child: _RecipeDetails(recipe: recipe)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _RecipeArtwork(recipe: recipe)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 9, 13, 11),
                  child: _RecipeDetails(recipe: recipe, compact: true),
                ),
              ],
            ),
    );
  }
}

class _RecipeArtwork extends StatelessWidget {
  const _RecipeArtwork({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: recipe.color,
      child: Stack(
        children: [
          Center(
            child: Text(recipe.emoji, style: const TextStyle(fontSize: 56)),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                recipe.match,
                style: const TextStyle(
                  color: _green,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipeDetails extends StatelessWidget {
  const _RecipeDetails({required this.recipe, this.compact = false});

  final Recipe recipe;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          recipe.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.schedule_rounded, size: 14, color: _muted),
            const SizedBox(width: 4),
            Text(
              recipe.duration,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
            const SizedBox(width: 11),
            const Icon(
              Icons.signal_cellular_alt_rounded,
              size: 14,
              color: _muted,
            ),
            const SizedBox(width: 4),
            Text(
              recipe.difficulty,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
          ],
        ),
        if (!compact) ...[
          const SizedBox(height: 14),
          SizedBox(
            height: 36,
            child: FilledButton(
              onPressed: () {},
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Ver receta'),
            ),
          ),
        ],
      ],
    );
  }
}

class _ShoppingPage extends StatelessWidget {
  const _ShoppingPage({
    required this.items,
    required this.onAdd,
    required this.onToggle,
  });

  final List<ShoppingItem> items;
  final VoidCallback onAdd;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final pendingCount = items.where((item) => !item.isChecked).length;
    return _PageScaffold(
      title: 'Lista de compras',
      subtitle: 'Organiza lo que necesitas para la semana.',
      action: IconButton.filledTonal(
        onPressed: onAdd,
        tooltip: 'Agregar producto',
        icon: const Icon(Icons.add),
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: _green,
            borderRadius: BorderRadius.circular(19),
          ),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu próxima visita al súper',
                      style: TextStyle(color: Color(0xFFDCE9DE), fontSize: 12),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Lista inteligente 🛒',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$pendingCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'pendientes',
                    style: TextStyle(color: Color(0xFFDCE9DE), fontSize: 10),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 23),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Productos',
                style: TextStyle(
                  color: _ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${items.length} en total',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (var index = 0; index < items.length; index++)
          _ShoppingItemTile(item: items[index], onTap: () => onToggle(index)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar otro producto'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _green,
            minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: Color(0xFFD9E3D8)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Row(
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFFB77924), size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Esta lista se puede completar con los ingredientes que les faltan a tus recetas.',
                style: TextStyle(color: _muted, fontSize: 12, height: 1.4),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ShoppingItemTile extends StatelessWidget {
  const _ShoppingItemTile({required this.item, required this.onTap});

  final ShoppingItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Row(
            children: [
              Icon(
                item.isChecked
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: item.isChecked ? _green : const Color(0xFFB8C0B8),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  item.name,
                  style: TextStyle(
                    color: item.isChecked ? _muted : _ink,
                    decoration: item.isChecked
                        ? TextDecoration.lineThrough
                        : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.drag_indicator_rounded,
                color: Color(0xFFCDD2CC),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageScaffold extends StatelessWidget {
  const _PageScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
    this.action,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        final contentWidth = constraints.maxWidth > 1000
            ? 1000.0
            : constraints.maxWidth;
        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 5),
            Text(subtitle, style: const TextStyle(color: _muted, fontSize: 12)),
          ],
        );
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Center(
              child: SizedBox(
                width: contentWidth,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 16 : 24,
                    19,
                    compact ? 16 : 24,
                    28,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (compact) ...[
                        titleBlock,
                        if (action != null) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: action!,
                          ),
                        ],
                      ] else
                        Row(
                          children: [
                            Expanded(child: titleBlock),
                            ?action,
                          ],
                        ),
                      const SizedBox(height: 22),
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class PantryItem {
  PantryItem(
    this.name,
    this.quantity,
    this.expiry,
    this.emoji,
    this.isExpiring, {
    this.barcode,
    this.isSample = false,
  });

  final String name;
  final String quantity;
  final String expiry;
  final String emoji;
  final bool isExpiring;
  final String? barcode;
  final bool isSample;

  Map<String, Object?> toJson() => {
    'name': name,
    'quantity': quantity,
    'expiry': expiry,
    'emoji': emoji,
    'isExpiring': isExpiring,
    'barcode': barcode,
    'isSample': isSample,
  };

  factory PantryItem.fromJson(Map<String, dynamic> json) => PantryItem(
    json['name'] as String,
    json['quantity'] as String,
    json['expiry'] as String,
    json['emoji'] as String,
    json['isExpiring'] as bool,
    barcode: json['barcode'] as String?,
    isSample: json['isSample'] as bool? ?? false,
  );
}

class ShoppingItem {
  ShoppingItem(this.name, this.isChecked);

  final String name;
  bool isChecked;
}

class Recipe {
  Recipe(
    this.name,
    this.duration,
    this.difficulty,
    this.emoji,
    this.color,
    this.match,
  );

  final String name;
  final String duration;
  final String difficulty;
  final String emoji;
  final Color color;
  final String match;
}
