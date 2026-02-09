import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ExpenseProApp());
}

// ================= APP =================
class ExpenseProApp extends StatelessWidget {
  const ExpenseProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Expense Pro Tracker',
      theme: ThemeData(
        primarySwatch: Colors.orange,
        scaffoldBackgroundColor: Colors.black,
        brightness: Brightness.dark,
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Colors.white),
          bodyMedium: TextStyle(color: Colors.white),
        ),
      ),
      home: const SignupPage(),
    );
  }
}

// ================= SIGNUP / LOGIN =================
class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final userController = TextEditingController();
  final passwordController = TextEditingController();

  String savedUsername = '';
  String savedPassword = '';
  bool isLogin = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFF6B35), Color(0xFFF7931E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_circle, size: 80, color: Colors.white),
                const SizedBox(height: 20),
                Text(
                  isLogin ? 'Login' : 'Sign Up',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: userController,
                  style: const TextStyle(color: Colors.black),
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    labelStyle: TextStyle(color: Colors.black54),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passwordController,
                  style: const TextStyle(color: Colors.black),
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    labelStyle: TextStyle(color: Colors.black54),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 50,
                      vertical: 15,
                    ),
                  ),
                  onPressed: () async {
                    try {
                      if (!isLogin) {
                        // Sign Up with Firebase
                        final userCredential = await FirebaseAuth.instance
                            .createUserWithEmailAndPassword(
                              email: "${userController.text}@expenseapp.com",
                              password: passwordController.text,
                            );

                        savedUsername = userController.text;
                        savedPassword = passwordController.text;

                        // Create user document
                        await FirebaseFirestore.instance
                            .collection('users')
                            .doc(userCredential.user!.uid)
                            .set({
                              'username': savedUsername,
                              'email': "${userController.text}@expenseapp.com",
                              'createdAt': FieldValue.serverTimestamp(),
                              'notificationSettings': {
                                'budgetAlerts': true,
                                'recurringReminders': true,
                                'dailyReminder': false,
                                'weeklySummary': true,
                              },
                            });

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Signup successful!')),
                        );
                        setState(() => isLogin = true);
                        userController.clear();
                        passwordController.clear();
                      } else {
                        // Login with Firebase
                        await FirebaseAuth.instance.signInWithEmailAndPassword(
                          email: "${userController.text}@expenseapp.com",
                          password: passwordController.text,
                        );

                        // Get user data
                        final user = FirebaseAuth.instance.currentUser;
                        if (user != null) {
                          final userDoc = await FirebaseFirestore.instance
                              .collection('users')
                              .doc(user.uid)
                              .get();

                          savedUsername =
                              userDoc.data()?['username'] ??
                              userController.text;
                          savedPassword = passwordController.text;

                          // Check for recurring transactions due today
                          _checkRecurringTransactions(user.uid);

                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  IncomeSetupPage(username: savedUsername),
                            ),
                          );
                        }
                      }
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error: ${e.toString()}')),
                      );
                    }
                  },
                  child: Text(isLogin ? 'Login' : 'Sign Up'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    setState(() {
                      isLogin = !isLogin;
                      userController.clear();
                      passwordController.clear();
                    });
                  },
                  child: Text(
                    isLogin
                        ? 'Create new account'
                        : 'Already have account? Login',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _checkRecurringTransactions(String userId) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('recurring_transactions')
          .where('nextDueDate', isLessThanOrEqualTo: Timestamp.fromDate(today))
          .where('isActive', isEqualTo: true)
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final amount = data['amount'] as double;
        final category = data['category'] as String;
        final title = data['title'] as String;
        final frequency = data['frequency'] as String;

        // Add as expense
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('expenses')
            .add({
              'title': title,
              'amount': amount,
              'category': category,
              'date': Timestamp.now(),
              'isRecurring': true,
              'recurringId': doc.id,
            });

        // Calculate next due date
        DateTime nextDueDate = _calculateNextDueDate(frequency, today);

        // Update next due date
        await doc.reference.update({
          'nextDueDate': Timestamp.fromDate(nextDueDate),
          'lastProcessed': Timestamp.now(),
        });
      }
    } catch (e) {
      print('Error checking recurring transactions: $e');
    }
  }

  DateTime _calculateNextDueDate(String frequency, DateTime currentDate) {
    switch (frequency) {
      case 'Weekly':
        return currentDate.add(const Duration(days: 7));
      case 'Bi-weekly':
        return currentDate.add(const Duration(days: 14));
      case 'Monthly':
        return DateTime(
          currentDate.year,
          currentDate.month + 1,
          currentDate.day,
        );
      case 'Quarterly':
        return DateTime(
          currentDate.year,
          currentDate.month + 3,
          currentDate.day,
        );
      case 'Yearly':
        return DateTime(
          currentDate.year + 1,
          currentDate.month,
          currentDate.day,
        );
      default:
        return currentDate.add(const Duration(days: 30));
    }
  }
}

// ================= INCOME & BUDGET SETUP =================
class IncomeSetupPage extends StatefulWidget {
  final String username;
  const IncomeSetupPage({required this.username, super.key});

  @override
  State<IncomeSetupPage> createState() => _IncomeSetupPageState();
}

class _IncomeSetupPageState extends State<IncomeSetupPage> {
  final incomeController = TextEditingController();
  final categories = ['Food', 'Travel', 'Bills', 'Shopping'];
  final Map<String, TextEditingController> categoryControllers = {};

  @override
  void initState() {
    super.initState();
    for (var cat in categories)
      categoryControllers[cat] = TextEditingController();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Setup Budget & Income',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            TextField(
              controller: incomeController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Monthly Income',
                labelStyle: TextStyle(color: Colors.white70),
                enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.white30),
                ),
                focusedBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: Colors.orange),
                ),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 20),
            const Text(
              'Set Category-wise Budget',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            ...categories.map(
              (cat) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: TextField(
                  controller: categoryControllers[cat],
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: '$cat Budget',
                    labelStyle: const TextStyle(color: Colors.white70),
                    enabledBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.white30),
                    ),
                    focusedBorder: const UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.orange),
                    ),
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onPressed: () async {
                Map<String, double> budget = {};
                for (var cat in categories)
                  budget[cat] =
                      double.tryParse(categoryControllers[cat]!.text) ?? 0;
                double income = double.tryParse(incomeController.text) ?? 0;

                // Save to Firebase
                final user = FirebaseAuth.instance.currentUser;
                if (user != null) {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(user.uid)
                      .update({
                        'income': income,
                        'budgets': budget,
                        'notificationSettings.budgetAlerts': true,
                        'notificationSettings.recurringReminders': true,
                        'notificationSettings.dailyReminder': false,
                        'notificationSettings.weeklySummary': true,
                      });
                }

                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HomeTabs(
                      username: widget.username,
                      income: income,
                      budgets: budget,
                    ),
                  ),
                );
              },
              child: const Text('Continue to App'),
            ),
          ],
        ),
      ),
    );
  }
}

// ================= PROFILE PAGE =================
class ProfilePage extends StatefulWidget {
  final String username;
  final Function(Map<String, bool>)? onSettingsUpdated;

  const ProfilePage({
    required this.username,
    this.onSettingsUpdated,
    super.key,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? userData;
  bool isLoading = true;
  Map<String, bool> notificationSettings = {
    'budgetAlerts': true,
    'recurringReminders': true,
    'dailyReminder': false,
    'weeklySummary': true,
  };

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        setState(() {
          userData = userDoc.data();
          if (userDoc.data()?['notificationSettings'] != null) {
            notificationSettings = Map<String, bool>.from(
              userDoc.data()?['notificationSettings'],
            );
          }
          isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> _updateNotificationSettings() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'notificationSettings': notificationSettings});

        // Call the callback to update parent state
        if (widget.onSettingsUpdated != null) {
          widget.onSettingsUpdated!(notificationSettings);
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification settings updated')),
        );
      }
    } catch (e) {
      print('Error updating notification settings: $e');
    }
  }

  Future<void> _logout(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SignupPage()),
        (route) => false,
      );
    } catch (e) {
      print('Error logging out: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        title: const Text('Profile', style: TextStyle(color: Colors.white)),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Profile Avatar
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.orange, width: 3),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF6B35), Color(0xFFF7931E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: const Icon(
                      Icons.person,
                      size: 60,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Username
                  Text(
                    widget.username,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Email
                  Text(
                    userData?['email'] ?? 'No email',
                    style: const TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const SizedBox(height: 30),

                  // User Info Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Account Information',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildInfoRow('Username', widget.username),
                        const Divider(color: Colors.white24),
                        _buildInfoRow('Email', userData?['email'] ?? 'N/A'),
                        const Divider(color: Colors.white24),
                        _buildInfoRow(
                          'Member Since',
                          userData?['createdAt'] != null
                              ? DateFormat('MMM dd, yyyy').format(
                                  (userData!['createdAt'] as Timestamp)
                                      .toDate(),
                                )
                              : 'N/A',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Notification Settings Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.grey[900],
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Notification Settings',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildNotificationToggle(
                          'Budget Alerts',
                          'Get notified when approaching budget limits',
                          'budgetAlerts',
                        ),
                        const Divider(color: Colors.white24),
                        _buildNotificationToggle(
                          'Recurring Reminders',
                          'Reminders for upcoming recurring bills',
                          'recurringReminders',
                        ),
                        const Divider(color: Colors.white24),
                        _buildNotificationToggle(
                          'Daily Spending Reminder',
                          'Daily summary of your spending',
                          'dailyReminder',
                        ),
                        const Divider(color: Colors.white24),
                        _buildNotificationToggle(
                          'Weekly Summary',
                          'Weekly spending report',
                          'weeklySummary',
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 50),
                          ),
                          onPressed: _updateNotificationSettings,
                          child: const Text('Save Notification Settings'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),

                  // Logout Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[900],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text(
                        'Logout',
                        style: TextStyle(fontSize: 18),
                      ),
                      onPressed: () => _showLogoutConfirmation(context),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Quick Logout Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey[800],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _logout(context),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.exit_to_app, size: 18),
                          SizedBox(width: 8),
                          Text('Quick Logout'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 16),
          ),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationToggle(
    String title,
    String subtitle,
    String settingKey,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        Switch(
          value: notificationSettings[settingKey] ?? false,
          onChanged: (value) {
            setState(() {
              notificationSettings[settingKey] = value;
            });
          },
          activeColor: Colors.orange,
        ),
      ],
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Confirm Logout',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.orange)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _logout(context);
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

// ================= DATA MODELS =================
class Expense {
  String? id;
  String title;
  double amount;
  String category;
  final DateTime date;
  DateTime? dueDate;
  bool important;
  bool isSubscription;
  bool isRecurring;
  String? recurringId;

  Expense(
    this.title,
    this.amount,
    this.category,
    this.date, {
    this.id,
    this.dueDate,
    this.important = false,
    this.isSubscription = false,
    this.isRecurring = false,
    this.recurringId,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'amount': amount,
      'category': category,
      'date': Timestamp.fromDate(date),
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
      'important': important,
      'isSubscription': isSubscription,
      'isRecurring': isRecurring,
      'recurringId': recurringId,
    };
  }

  static Expense fromMap(Map<String, dynamic> map, String id) {
    return Expense(
      map['title'],
      (map['amount'] as num).toDouble(),
      map['category'],
      (map['date'] as Timestamp).toDate(),
      id: id,
      dueDate: map['dueDate'] != null
          ? (map['dueDate'] as Timestamp).toDate()
          : null,
      important: map['important'] ?? false,
      isSubscription: map['isSubscription'] ?? false,
      isRecurring: map['isRecurring'] ?? false,
      recurringId: map['recurringId'],
    );
  }
}

class Subscription {
  String? id;
  final String name;
  final double cost;
  final DateTime createdAt;

  Subscription(this.name, this.cost, {this.id, DateTime? createdAt})
    : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'cost': cost,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  static Subscription fromMap(Map<String, dynamic> map, String id) {
    return Subscription(
      map['name'],
      (map['cost'] as num).toDouble(),
      id: id,
      createdAt: (map['createdAt'] as Timestamp).toDate(),
    );
  }
}

class RecurringTransaction {
  String? id;
  final String title;
  final double amount;
  final String category;
  final String
  frequency; // 'Weekly', 'Monthly', 'Yearly', 'Bi-weekly', 'Quarterly'
  final DateTime startDate;
  DateTime nextDueDate;
  bool isActive;
  bool autoDeduct;
  DateTime? lastProcessed;

  RecurringTransaction({
    this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.frequency,
    required this.startDate,
    required this.nextDueDate,
    this.isActive = true,
    this.autoDeduct = true,
    this.lastProcessed,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'amount': amount,
      'category': category,
      'frequency': frequency,
      'startDate': Timestamp.fromDate(startDate),
      'nextDueDate': Timestamp.fromDate(nextDueDate),
      'isActive': isActive,
      'autoDeduct': autoDeduct,
      'lastProcessed': lastProcessed != null
          ? Timestamp.fromDate(lastProcessed!)
          : null,
    };
  }

  static RecurringTransaction fromMap(Map<String, dynamic> map, String id) {
    return RecurringTransaction(
      id: id,
      title: map['title'],
      amount: (map['amount'] as num).toDouble(),
      category: map['category'],
      frequency: map['frequency'],
      startDate: (map['startDate'] as Timestamp).toDate(),
      nextDueDate: (map['nextDueDate'] as Timestamp).toDate(),
      isActive: map['isActive'] ?? true,
      autoDeduct: map['autoDeduct'] ?? true,
      lastProcessed: map['lastProcessed'] != null
          ? (map['lastProcessed'] as Timestamp).toDate()
          : null,
    );
  }

  DateTime calculateNextDueDate() {
    switch (frequency) {
      case 'Weekly':
        return nextDueDate.add(const Duration(days: 7));
      case 'Bi-weekly':
        return nextDueDate.add(const Duration(days: 14));
      case 'Monthly':
        return DateTime(
          nextDueDate.year,
          nextDueDate.month + 1,
          nextDueDate.day,
        );
      case 'Quarterly':
        return DateTime(
          nextDueDate.year,
          nextDueDate.month + 3,
          nextDueDate.day,
        );
      case 'Yearly':
        return DateTime(
          nextDueDate.year + 1,
          nextDueDate.month,
          nextDueDate.day,
        );
      default:
        return nextDueDate.add(const Duration(days: 30));
    }
  }
}

// ================= HOME TABS =================
class HomeTabs extends StatefulWidget {
  final String username;
  final double income;
  final Map<String, double> budgets;
  const HomeTabs({
    required this.username,
    required this.income,
    required this.budgets,
    super.key,
  });

  @override
  State<HomeTabs> createState() => _HomeTabsState();
}

class _HomeTabsState extends State<HomeTabs>
    with SingleTickerProviderStateMixin {
  int currentIndex = 0;
  final List<Expense> expenses = [];
  final List<Subscription> subscriptions = [];
  final List<RecurringTransaction> recurringTransactions = [];
  late Map<String, double> budgets;

  final categories = ['Food', 'Travel', 'Bills', 'Shopping'];
  final searchController = TextEditingController();
  DateTime? filterStart;
  DateTime? filterEnd;

  late TabController tabController;

  // For analytics month selection
  DateTime selectedMonth = DateTime.now();

  // Scroll controller for home tab
  final ScrollController _homeScrollController = ScrollController();
  bool _showScrollButtons = false;

  // Notification settings
  Map<String, bool> notificationSettings = {
    'budgetAlerts': true,
    'recurringReminders': true,
    'dailyReminder': false,
    'weeklySummary': true,
  };

  @override
  void initState() {
    super.initState();
    budgets = Map.from(widget.budgets);
    tabController = TabController(length: 5, vsync: this);
    _loadUserData();
    _loadExpenses();
    _loadSubscriptions();
    _loadRecurringTransactions();
    _checkBudgetAlerts();
    _checkRecurringDueSoon();

    // Add scroll listener
    _homeScrollController.addListener(() {
      if (_homeScrollController.hasClients) {
        final showButtons =
            _homeScrollController.position.maxScrollExtent > 100;
        if (showButtons != _showScrollButtons) {
          setState(() => _showScrollButtons = showButtons);
        }
      }
    });

    // Schedule daily check for recurring transactions
    _scheduleDailyRecurringCheck();
  }

  void _updateNotificationSettings(Map<String, bool> newSettings) {
    setState(() {
      notificationSettings = newSettings;
    });
    _checkBudgetAlerts();
    _checkRecurringDueSoon();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (userDoc.data()?['notificationSettings'] != null) {
          setState(() {
            notificationSettings = Map<String, bool>.from(
              userDoc.data()?['notificationSettings'],
            );
          });
        }
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  Future<void> _scheduleDailyRecurringCheck() async {
    // Check for recurring transactions every time the app starts
    _checkAndProcessRecurringTransactions();
  }

  Future<void> _checkAndProcessRecurringTransactions() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('recurring_transactions')
            .where(
              'nextDueDate',
              isLessThanOrEqualTo: Timestamp.fromDate(today),
            )
            .where('isActive', isEqualTo: true)
            .where('autoDeduct', isEqualTo: true)
            .get();

        for (var doc in snapshot.docs) {
          final data = doc.data();
          final amount = data['amount'] as double;
          final category = data['category'] as String;
          final title = data['title'] as String;
          final frequency = data['frequency'] as String;
          final nextDueDate = (data['nextDueDate'] as Timestamp).toDate();

          // Check if this transaction was already processed today
          final existingExpense = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('expenses')
              .where('recurringId', isEqualTo: doc.id)
              .where(
                'date',
                isGreaterThanOrEqualTo: Timestamp.fromDate(
                  DateTime(now.year, now.month, now.day),
                ),
              )
              .get();

          if (existingExpense.docs.isEmpty) {
            // Add as expense
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('expenses')
                .add({
                  'title': title,
                  'amount': amount,
                  'category': category,
                  'date': Timestamp.now(),
                  'isRecurring': true,
                  'recurringId': doc.id,
                });

            // Calculate next due date
            DateTime newNextDueDate = _calculateNextDueDate(
              frequency,
              nextDueDate,
            );

            // Update next due date
            await doc.reference.update({
              'nextDueDate': Timestamp.fromDate(newNextDueDate),
              'lastProcessed': Timestamp.now(),
            });

            // Show notification if enabled
            if (notificationSettings['recurringReminders'] == true) {
              _showAlertNotification(
                'Recurring Transaction Added',
                '$title of Rs ${amount.toStringAsFixed(2)} has been added to your expenses.',
                Colors.blue,
              );
            }
          }
        }

        // Reload data
        if (snapshot.docs.isNotEmpty) {
          await _loadExpenses();
          await _loadRecurringTransactions();
        }
      }
    } catch (e) {
      print('Error processing recurring transactions: $e');
    }
  }

  DateTime _calculateNextDueDate(String frequency, DateTime currentDate) {
    switch (frequency) {
      case 'Weekly':
        return currentDate.add(const Duration(days: 7));
      case 'Bi-weekly':
        return currentDate.add(const Duration(days: 14));
      case 'Monthly':
        return DateTime(
          currentDate.year,
          currentDate.month + 1,
          currentDate.day,
        );
      case 'Quarterly':
        return DateTime(
          currentDate.year,
          currentDate.month + 3,
          currentDate.day,
        );
      case 'Yearly':
        return DateTime(
          currentDate.year + 1,
          currentDate.month,
          currentDate.day,
        );
      default:
        return currentDate.add(const Duration(days: 30));
    }
  }

  Future<void> _checkRecurringDueSoon() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && notificationSettings['recurringReminders'] == true) {
        final now = DateTime.now();
        final threeDaysFromNow = now.add(const Duration(days: 3));

        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('recurring_transactions')
            .where(
              'nextDueDate',
              isLessThanOrEqualTo: Timestamp.fromDate(threeDaysFromNow),
            )
            .where('nextDueDate', isGreaterThan: Timestamp.fromDate(now))
            .where('isActive', isEqualTo: true)
            .get();

        for (var doc in snapshot.docs) {
          final data = doc.data();
          final title = data['title'] as String;
          final amount = data['amount'] as double;
          final nextDueDate = (data['nextDueDate'] as Timestamp).toDate();
          final daysUntilDue = nextDueDate.difference(now).inDays;

          if (daysUntilDue <= 3 && daysUntilDue > 0) {
            _showAlertNotification(
              'Upcoming Recurring Payment',
              '$title of Rs ${amount.toStringAsFixed(2)} is due in $daysUntilDue day(s)',
              Colors.orange,
            );
          }
        }
      }
    } catch (e) {
      print('Error checking recurring due soon: $e');
    }
  }

  void _showAlertNotification(String title, String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  color == Colors.orange ? Icons.warning : Icons.notifications,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(message, style: const TextStyle(color: Colors.white70)),
          ],
        ),
        backgroundColor: color,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _checkBudgetAlerts() async {
    if (notificationSettings['budgetAlerts'] != true) return;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Calculate current month's expenses by category
        final now = DateTime.now();
        final firstDayOfMonth = DateTime(now.year, now.month, 1);

        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('expenses')
            .where(
              'date',
              isGreaterThanOrEqualTo: Timestamp.fromDate(firstDayOfMonth),
            )
            .get();

        Map<String, double> categorySpending = {};
        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final category = data['category'] as String;
          final amount = (data['amount'] as num).toDouble();
          categorySpending[category] =
              (categorySpending[category] ?? 0) + amount;
        }

        // Check each category against budget
        for (var category in categories) {
          final spent = categorySpending[category] ?? 0;
          final budget = budgets[category] ?? 0;

          if (budget > 0) {
            final percentage = spent / budget;

            if (percentage >= 1.0) {
              _showAlertNotification(
                'Budget Exceeded! 🚨',
                'You\'ve exceeded your $category budget (Rs ${spent.toStringAsFixed(2)} / Rs ${budget.toStringAsFixed(2)})',
                Colors.red,
              );
            } else if (percentage >= 0.8) {
              _showAlertNotification(
                'Budget Warning ⚠️',
                'You\'ve used ${(percentage * 100).toStringAsFixed(0)}% of your $category budget',
                Colors.orange,
              );
            }
          }
        }

        // Daily spending reminder
        if (notificationSettings['dailyReminder'] == true) {
          final today = DateTime(now.year, now.month, now.day);
          final todayExpenses = snapshot.docs.where((doc) {
            final date = (doc.data()['date'] as Timestamp).toDate();
            return date.year == today.year &&
                date.month == today.month &&
                date.day == today.day;
          }).toList();

          double todayTotal = 0;
          for (var doc in todayExpenses) {
            todayTotal += (doc.data()['amount'] as num).toDouble();
          }

          if (todayTotal > 0) {
            _showAlertNotification(
              'Today\'s Spending 💰',
              'You\'ve spent Rs ${todayTotal.toStringAsFixed(2)} today',
              Colors.blue,
            );
          }
        }
      }
    } catch (e) {
      print('Error checking budget alerts: $e');
    }
  }

  @override
  void dispose() {
    _homeScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadExpenses() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('expenses')
            .orderBy('date', descending: true)
            .get();

        setState(() {
          expenses.clear();
          for (var doc in snapshot.docs) {
            expenses.add(
              Expense.fromMap(doc.data() as Map<String, dynamic>, doc.id),
            );
          }
        });
      }
    } catch (e) {
      print('Error loading expenses: $e');
    }
  }

  Future<void> _loadSubscriptions() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('subscriptions')
            .get();

        setState(() {
          subscriptions.clear();
          for (var doc in snapshot.docs) {
            subscriptions.add(
              Subscription.fromMap(doc.data() as Map<String, dynamic>, doc.id),
            );
          }
        });
      }
    } catch (e) {
      print('Error loading subscriptions: $e');
    }
  }

  Future<void> _loadRecurringTransactions() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('recurring_transactions')
            .orderBy('nextDueDate')
            .get();

        setState(() {
          recurringTransactions.clear();
          for (var doc in snapshot.docs) {
            recurringTransactions.add(
              RecurringTransaction.fromMap(
                doc.data() as Map<String, dynamic>,
                doc.id,
              ),
            );
          }
        });
      }
    } catch (e) {
      print('Error loading recurring transactions: $e');
    }
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Confirm Logout',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.orange)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await FirebaseAuth.instance.signOut();
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (_) => const SignupPage()),
                  (route) => false,
                );
              } catch (e) {
                print('Error logging out: $e');
              }
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _scrollToTop() {
    _homeScrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  void _scrollToBottom() {
    _homeScrollController.animateTo(
      _homeScrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> screens = [
      buildHomeTab(),
      buildAnalyticsTab(),
      buildSubscriptionsTab(),
      buildBudgetTab(),
      buildRecurringTransactionsTab(),
      ProfilePage(
        username: widget.username,
        onSettingsUpdated: _updateNotificationSettings,
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        title: Text(
          'Hello, ${widget.username}',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications, color: Colors.orange),
            onPressed: () {
              _checkBudgetAlerts();
              _checkRecurringDueSoon();
            },
          ),
          PopupMenuButton(
            icon: const Icon(Icons.more_vert, color: Colors.orange),
            color: Colors.grey[900],
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: const [
                    Icon(Icons.person, color: Colors.orange),
                    SizedBox(width: 10),
                    Text('Profile', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: const [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 10),
                    Text('Logout', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'profile') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfilePage(
                      username: widget.username,
                      onSettingsUpdated: _updateNotificationSettings,
                    ),
                  ),
                );
              } else if (value == 'logout') {
                _showLogoutConfirmation(context);
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          screens[currentIndex],
          // Scroll buttons for home tab only
          if (currentIndex == 0 && _showScrollButtons)
            Positioned(
              right: 16,
              bottom: 80,
              child: Column(
                children: [
                  FloatingActionButton(
                    heroTag: 'scrollTop',
                    mini: true,
                    backgroundColor: Colors.grey[800],
                    onPressed: _scrollToTop,
                    child: const Icon(Icons.arrow_upward, color: Colors.orange),
                  ),
                  const SizedBox(height: 10),
                  FloatingActionButton(
                    heroTag: 'scrollBottom',
                    mini: true,
                    backgroundColor: Colors.grey[800],
                    onPressed: _scrollToBottom,
                    child: const Icon(
                      Icons.arrow_downward,
                      color: Colors.orange,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.grey[900],
        currentIndex: currentIndex,
        selectedItemColor: Colors.orange,
        unselectedItemColor: Colors.grey,
        onTap: (index) => setState(() => currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics),
            label: 'Analytics',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.subscriptions),
            label: 'Subscriptions',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet),
            label: 'Budget',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.repeat), label: 'Recurring'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
      floatingActionButton: currentIndex == 0
          ? FloatingActionButton(
              backgroundColor: Colors.orange,
              child: const Icon(Icons.add, color: Colors.white),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.grey[900],
                  builder: (_) => AddExpenseSheet(
                    addExpense: addExpense,
                    budgets: budgets,
                    expenses: expenses,
                  ),
                );
              },
            )
          : null,
    );
  }

  // ================= EXPENSE FUNCTIONS =================
  void addExpense(
    String title,
    double amount,
    String category, {
    DateTime? dueDate,
    bool isSubscription = false,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('expenses')
            .add({
              'title': title,
              'amount': amount,
              'category': category,
              'date': Timestamp.now(),
              'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
              'important': false,
              'isSubscription': isSubscription,
            });

        await _loadExpenses(); // Refresh the list

        // Check budget alerts after adding expense
        _checkBudgetAlerts();
      }
    } catch (e) {
      print('Error adding expense: $e');
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Expense added successfully')));
  }

  void deleteExpense(int index) async {
    Expense removed = expenses[index];
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && removed.id != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('expenses')
            .doc(removed.id)
            .delete();

        setState(() => expenses.removeAt(index));
      }
    } catch (e) {
      print('Error deleting expense: $e');
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Expense deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            if (removed.id != null) {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .collection('expenses')
                    .doc(removed.id)
                    .set(removed.toMap());
              }
            }
            setState(() => expenses.insert(index, removed));
          },
        ),
      ),
    );
  }

  void toggleImportant(Expense e) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && e.id != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('expenses')
            .doc(e.id)
            .update({'important': !e.important});

        setState(() => e.important = !e.important);
      }
    } catch (e) {
      print('Error toggling important: $e');
    }
  }

  void addSubscription(String name, double cost) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Add to subscriptions collection
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('subscriptions')
            .add({'name': name, 'cost': cost, 'createdAt': Timestamp.now()});

        // Add as expense
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('expenses')
            .add({
              'title': name,
              'amount': cost,
              'category': 'Bills',
              'date': Timestamp.now(),
              'isSubscription': true,
              'important': false,
            });

        await _loadExpenses();
        await _loadSubscriptions();
      }
    } catch (e) {
      print('Error adding subscription: $e');
    }
  }

  Future<void> addRecurringTransaction({
    required String title,
    required double amount,
    required String category,
    required String frequency,
    required DateTime startDate,
    bool autoDeduct = true,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final nextDueDate = _calculateNextDueDate(frequency, startDate);

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('recurring_transactions')
            .add({
              'title': title,
              'amount': amount,
              'category': category,
              'frequency': frequency,
              'startDate': Timestamp.fromDate(startDate),
              'nextDueDate': Timestamp.fromDate(nextDueDate),
              'isActive': true,
              'autoDeduct': autoDeduct,
              'createdAt': Timestamp.now(),
            });

        await _loadRecurringTransactions();

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$frequency recurring transaction added'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error adding recurring transaction: $e');
    }
  }

  Future<void> toggleRecurringTransactionStatus(
    String id,
    bool isActive,
  ) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('recurring_transactions')
            .doc(id)
            .update({'isActive': isActive});

        await _loadRecurringTransactions();
      }
    } catch (e) {
      print('Error toggling recurring transaction: $e');
    }
  }

  Future<void> deleteRecurringTransaction(String id) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('recurring_transactions')
            .doc(id)
            .delete();

        await _loadRecurringTransactions();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Recurring transaction deleted'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error deleting recurring transaction: $e');
    }
  }

  void updateBudget(String category, double limit) =>
      setState(() => budgets[category] = limit);

  IconData getCategoryIcon(String category) {
    switch (category) {
      case 'Food':
        return Icons.fastfood;
      case 'Travel':
        return Icons.directions_car;
      case 'Bills':
        return Icons.receipt_long;
      case 'Shopping':
        return Icons.shopping_cart;
      default:
        return Icons.attach_money;
    }
  }

  IconData getFrequencyIcon(String frequency) {
    switch (frequency) {
      case 'Weekly':
        return Icons.today;
      case 'Bi-weekly':
        return Icons.calendar_today;
      case 'Monthly':
        return Icons.event;
      case 'Quarterly':
        return Icons.calendar_view_month;
      case 'Yearly':
        return Icons.calendar_view_day;
      default:
        return Icons.repeat;
    }
  }

  // ================= HOME TAB =================
  Widget buildHomeTab() {
    double totalExpense = expenses.fold(0, (sum, e) => sum + e.amount);

    Map<String, double> categoryTotals = {for (var c in categories) c: 0};
    for (var e in expenses)
      categoryTotals[e.category] = (categoryTotals[e.category] ?? 0) + e.amount;

    List<Expense> filteredExpenses = expenses.where((e) {
      bool match = true;
      if (searchController.text.isNotEmpty)
        match &= e.title.toLowerCase().contains(
          searchController.text.toLowerCase(),
        );
      if (filterStart != null)
        match &= e.date.isAfter(filterStart!.subtract(const Duration(days: 1)));
      if (filterEnd != null)
        match &= e.date.isBefore(filterEnd!.add(const Duration(days: 1)));
      return match;
    }).toList();

    // Check for upcoming recurring transactions
    final now = DateTime.now();
    final upcomingRecurring = recurringTransactions.where((rt) {
      return rt.isActive && rt.nextDueDate.isAfter(now);
    }).toList();

    return ListView(
      controller: _homeScrollController,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: searchController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: Colors.white70),
              hintText: 'Search expenses',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.grey[900],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        // VISA-STYLE CARD
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF6B35), Color(0xFFFFB199)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Balance Overview',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'EXPENSE PRO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Income',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rs ${widget.income.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              offset: Offset(1, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Expense',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rs ${totalExpense.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              offset: Offset(1, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Remaining',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Rs ${(widget.income - totalExpense).toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(
                            color: Colors.black26,
                            offset: Offset(1, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // UPCOMING RECURRING TRANSACTIONS CARD
        if (upcomingRecurring.isNotEmpty &&
            notificationSettings['recurringReminders'] == true)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[900]!.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.notifications_active,
                      color: Colors.blue,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Upcoming Recurring Payments',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...upcomingRecurring.take(3).map((rt) {
                  final daysUntilDue = rt.nextDueDate.difference(now).inDays;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: 4,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: Colors.blue.withOpacity(0.2),
                      child: Icon(
                        getFrequencyIcon(rt.frequency),
                        color: Colors.blue,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      rt.title,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    subtitle: Text(
                      'Due in $daysUntilDue days • Rs ${rt.amount.toStringAsFixed(2)}',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    trailing: daysUntilDue <= 3
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'SOON',
                              style: TextStyle(
                                color: Colors.orange,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : null,
                  );
                }).toList(),
                if (upcomingRecurring.length > 3)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => currentIndex = 4),
                      child: const Text(
                        'View All',
                        style: TextStyle(color: Colors.blue),
                      ),
                    ),
                  ),
              ],
            ),
          ),

        // RECOMMENDATION CARD
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey[900],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orange.withOpacity(0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_outline, color: Colors.orange, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Smart Spending Tips',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Track your expenses daily to stay within budget. Review your spending patterns weekly to identify areas where you can save more. Small savings today lead to financial freedom tomorrow. Remember, it\'s not about how much you earn, but how wisely you spend and save!',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (filteredExpenses.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Text(
                'No expenses yet',
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            ),
          )
        else
          ...filteredExpenses.map((e) {
            return GestureDetector(
              onLongPress: () => showModalBottomSheet(
                context: context,
                backgroundColor: Colors.grey[900],
                builder: (_) => SizedBox(
                  height: 150,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.edit, color: Colors.orange),
                        title: const Text(
                          'Edit',
                          style: TextStyle(color: Colors.white),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          showModalBottomSheet(
                            context: context,
                            backgroundColor: Colors.grey[900],
                            isScrollControlled: true,
                            builder: (_) => AddExpenseSheet(
                              addExpense:
                                  (title, amount, category, {dueDate}) async {
                                    try {
                                      final user =
                                          FirebaseAuth.instance.currentUser;
                                      if (user != null && e.id != null) {
                                        await FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(user.uid)
                                            .collection('expenses')
                                            .doc(e.id)
                                            .update({
                                              'title': title,
                                              'amount': amount,
                                              'category': category,
                                              'dueDate': dueDate != null
                                                  ? Timestamp.fromDate(dueDate!)
                                                  : null,
                                            });

                                        setState(() {
                                          e.title = title;
                                          e.amount = amount;
                                          e.category = category;
                                          e.dueDate = dueDate;
                                        });
                                      }
                                    } catch (error) {
                                      print('Error updating expense: $error');
                                    }
                                  },
                              budgets: budgets,
                              expenses: expenses,
                              isEditing: true,
                              existingExpense: e,
                            ),
                          );
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.delete, color: Colors.red),
                        title: const Text(
                          'Delete',
                          style: TextStyle(color: Colors.white),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          deleteExpense(expenses.indexOf(e));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.star, color: Colors.amber),
                        title: const Text(
                          'Toggle Important',
                          style: TextStyle(color: Colors.white),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          toggleImportant(e);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              child: Card(
                color: e.important ? Colors.amber[900] : Colors.grey[900],
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.orange.withOpacity(0.2),
                    child: Icon(
                      e.isSubscription
                          ? Icons.subscriptions
                          : getCategoryIcon(e.category),
                      color: Colors.orange,
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.title,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      if (e.isSubscription)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'SUB',
                            style: TextStyle(
                              color: Colors.purpleAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      if (e.isRecurring)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          margin: const EdgeInsets.only(left: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'RECURRING',
                            style: TextStyle(
                              color: Colors.blueAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    '${e.category} • ${DateFormat.yMMMd().format(e.date)}${e.dueDate != null ? ' • Due: ${DateFormat.yMMMd().format(e.dueDate!)}' : ''}',
                    style: const TextStyle(color: Colors.white60),
                  ),
                  trailing: Text(
                    'Rs ${e.amount.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange,
                    ),
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 100),
      ],
    );
  }

  // ================= ANALYTICS TAB =================
  Widget buildAnalyticsTab() {
    // Filter expenses by selected month
    List<Expense> monthExpenses = expenses.where((e) {
      return e.date.year == selectedMonth.year &&
          e.date.month == selectedMonth.month;
    }).toList();

    Map<String, double> categoryTotals = {for (var c in categories) c: 0};
    for (var e in monthExpenses)
      categoryTotals[e.category] = (categoryTotals[e.category] ?? 0) + e.amount;
    double total = categoryTotals.values.fold(0, (a, b) => a + b);

    // Find highest spending category
    String highestCategory = categories[0];
    double highestAmount = 0;
    for (var cat in categories) {
      if (categoryTotals[cat]! > highestAmount) {
        highestAmount = categoryTotals[cat]!;
        highestCategory = cat;
      }
    }

    // Vibrant colors for dark background
    List<Color> chartColors = [
      Colors.orange,
      Colors.blue,
      Colors.green,
      Colors.purple,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Month Selector
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey[900],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '📅 Select Month',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedMonth,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      builder: (context, child) {
                        return Theme(
                          data: ThemeData.dark().copyWith(
                            colorScheme: const ColorScheme.dark(
                              primary: Colors.orange,
                              onPrimary: Colors.white,
                              surface: Color(0xFF212121),
                              onSurface: Colors.white,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (picked != null) {
                      setState(() => selectedMonth = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      DateFormat('MMM yyyy').format(selectedMonth),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Category-wise Distribution',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 30),
          SizedBox(
            height: 250,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: categories.asMap().entries.map((entry) {
                int idx = entry.key;
                String cat = entry.value;
                double percent = total == 0 ? 0 : categoryTotals[cat]! / total;
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${(percent * 100).toStringAsFixed(1)}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 60,
                      height: 180 * percent + 20,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            chartColors[idx],
                            chartColors[idx].withOpacity(0.6),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: chartColors[idx].withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      cat,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 30),

          // MONTHLY SUMMARY CARD
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A237E), Color(0xFF283593)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('📊 ', style: TextStyle(fontSize: 24)),
                    const Text(
                      'Monthly Summary',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildSummaryRow(
                  '💰 Income',
                  'Rs ${widget.income.toStringAsFixed(2)}',
                  Colors.greenAccent,
                ),
                const SizedBox(height: 12),
                _buildSummaryRow(
                  '💸 Expense',
                  'Rs ${total.toStringAsFixed(2)}',
                  Colors.redAccent,
                ),
                const SizedBox(height: 12),
                _buildSummaryRow(
                  '🟢 Savings',
                  'Rs ${(widget.income - total).toStringAsFixed(2)}',
                  Colors.yellowAccent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // HIGHEST SPENDING CATEGORY CARD
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.deepOrange[700]!, Colors.deepOrange[900]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.deepOrange.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('🔥 ', style: TextStyle(fontSize: 24)),
                    const Text(
                      'Top Spending Category',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          highestCategory,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Rs ${highestAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        total == 0
                            ? '0%'
                            : '${((highestAmount / total) * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ================= SUBSCRIPTIONS TAB =================
  Widget buildSubscriptionsTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Add Subscription'),
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.grey[900],
                builder: (_) {
                  final nameController = TextEditingController();
                  final costController = TextEditingController();
                  return Padding(
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                      top: 20,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Add Subscription',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: nameController,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(
                            labelText: 'Name (e.g., Netflix, Spotify)',
                            labelStyle: TextStyle(color: Colors.white70),
                            enabledBorder: UnderlineInputBorder(
                              borderSide: BorderSide(color: Colors.white30),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: costController,
                          style: const TextStyle(color: Colors.white),
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Monthly Cost',
                            labelStyle: TextStyle(color: Colors.white70),
                            enabledBorder: UnderlineInputBorder(
                              borderSide: BorderSide(color: Colors.white30),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 40,
                              vertical: 14,
                            ),
                          ),
                          onPressed: () {
                            if (nameController.text.isEmpty ||
                                costController.text.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Please fill all fields'),
                                ),
                              );
                              return;
                            }
                            addSubscription(
                              nameController.text,
                              double.parse(costController.text),
                            );
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Subscription added & tracked as expense!',
                                ),
                              ),
                            );
                          },
                          child: const Text('Save Subscription'),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 10),
          Expanded(
            child: subscriptions.isEmpty
                ? const Center(
                    child: Text(
                      'No subscriptions yet',
                      style: TextStyle(color: Colors.white54, fontSize: 16),
                    ),
                  )
                : ListView.builder(
                    itemCount: subscriptions.length,
                    itemBuilder: (context, index) {
                      final sub = subscriptions[index];
                      return Card(
                        color: Colors.grey[900],
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.purple.withOpacity(0.2),
                            child: const Icon(
                              Icons.subscriptions,
                              color: Colors.purple,
                            ),
                          ),
                          title: Text(
                            sub.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: const Text(
                            'Monthly subscription',
                            style: TextStyle(color: Colors.white54),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.purple.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Rs ${sub.cost}',
                              style: const TextStyle(
                                color: Colors.purpleAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ================= BUDGET TAB =================
  Widget buildBudgetTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          // Budget Overview Card
          Card(
            color: Colors.grey[900],
            margin: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Budget Overview',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Track your spending against budget limits. Get alerts when you approach 80% of your budget.',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    onPressed: () {
                      _checkBudgetAlerts();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Checking budget alerts...'),
                        ),
                      );
                    },
                    child: const Text('Check Budget Status Now'),
                  ),
                ],
              ),
            ),
          ),

          // Category Budgets - FIXED: Now correctly calculates Travel expenses
          ...categories.map((cat) {
            double spent = expenses
                .where((e) => e.category == cat)
                .fold(0.0, (sum, e) => sum + e.amount);
            double limit = budgets[cat] ?? 0;
            double percent = limit == 0 ? 0 : spent / limit;

            return Card(
              color: Colors.grey[900],
              margin: const EdgeInsets.symmetric(vertical: 8),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.orange.withOpacity(0.2),
                        child: Icon(getCategoryIcon(cat), color: Colors.orange),
                      ),
                      title: Text(
                        cat,
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        'Spent: Rs ${spent.toStringAsFixed(2)} | Limit: Rs ${limit.toStringAsFixed(2)}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: percent >= 1.0
                              ? Colors.red.withOpacity(0.3)
                              : percent >= 0.8
                              ? Colors.orange.withOpacity(0.3)
                              : Colors.green.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${(percent * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            color: percent >= 1.0
                                ? Colors.redAccent
                                : percent >= 0.8
                                ? Colors.orangeAccent
                                : Colors.greenAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: percent > 1 ? 1 : percent,
                      backgroundColor: Colors.grey[800],
                      color: percent >= 1.0
                          ? Colors.red
                          : percent >= 0.8
                          ? Colors.orange
                          : Colors.green,
                      minHeight: 6,
                    ),
                    const SizedBox(height: 8),
                    if (percent >= 0.8 && percent < 1.0)
                      Row(
                        children: [
                          Icon(Icons.warning, color: Colors.orange, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Approaching budget limit',
                            style: TextStyle(
                              color: Colors.orange,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    if (percent >= 1.0)
                      Row(
                        children: [
                          Icon(Icons.error, color: Colors.red, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Budget exceeded!',
                            style: TextStyle(
                              color: Colors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  // ================= RECURRING TRANSACTIONS TAB =================
  Widget buildRecurringTransactionsTab() {
    final now = DateTime.now();
    final activeTransactions = recurringTransactions
        .where((rt) => rt.isActive)
        .toList();
    final inactiveTransactions = recurringTransactions
        .where((rt) => !rt.isActive)
        .toList();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Header with Add Button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recurring Transactions',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add Recurring'),
                onPressed: () => _showAddRecurringTransactionDialog(),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Auto-deduction Info Card
          Card(
            color: Colors.blue[900]!.withOpacity(0.2),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.info, color: Colors.blue, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Auto-deduction: Transactions with auto-deduct enabled will be automatically added on their due dates.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Active Transactions
          if (activeTransactions.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Active Recurring Transactions',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...activeTransactions.map((rt) {
                  final daysUntilDue = rt.nextDueDate.difference(now).inDays;
                  return Card(
                    color: Colors.grey[900],
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.blue.withOpacity(0.2),
                        child: Icon(
                          getFrequencyIcon(rt.frequency),
                          color: Colors.blue,
                        ),
                      ),
                      title: Text(
                        rt.title,
                        style: const TextStyle(color: Colors.white),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rs ${rt.amount.toStringAsFixed(2)} • ${rt.category} • ${rt.frequency}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today,
                                color: daysUntilDue <= 3
                                    ? Colors.orange
                                    : Colors.blue,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Next: ${DateFormat('MMM dd, yyyy').format(rt.nextDueDate)} (${daysUntilDue <= 0 ? 'Due' : '$daysUntilDue days'})',
                                style: TextStyle(
                                  color: daysUntilDue <= 3
                                      ? Colors.orange
                                      : Colors.blue,
                                  fontSize: 12,
                                ),
                              ),
                              if (rt.autoDeduct)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.autorenew,
                                        color: Colors.green,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Auto-deduct',
                                        style: TextStyle(
                                          color: Colors.green,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                      trailing: PopupMenuButton(
                        icon: const Icon(
                          Icons.more_vert,
                          color: Colors.white70,
                        ),
                        color: Colors.grey[900],
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'toggle',
                            child: Row(
                              children: [
                                Icon(Icons.pause, color: Colors.orange),
                                const SizedBox(width: 8),
                                const Text(
                                  'Pause',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.red),
                                const SizedBox(width: 8),
                                const Text(
                                  'Delete',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ],
                        onSelected: (value) {
                          if (value == 'toggle' && rt.id != null) {
                            toggleRecurringTransactionStatus(rt.id!, false);
                          } else if (value == 'delete' && rt.id != null) {
                            _showDeleteRecurringConfirmation(rt.id!);
                          }
                        },
                      ),
                    ),
                  );
                }).toList(),
              ],
            ),

          // Inactive Transactions
          if (inactiveTransactions.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                const Text(
                  'Paused Transactions',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ...inactiveTransactions.map((rt) {
                  return Card(
                    color: Colors.grey[800],
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.grey.withOpacity(0.2),
                        child: Icon(
                          getFrequencyIcon(rt.frequency),
                          color: Colors.grey,
                        ),
                      ),
                      title: Text(
                        rt.title,
                        style: const TextStyle(color: Colors.white60),
                      ),
                      subtitle: Text(
                        'Rs ${rt.amount.toStringAsFixed(2)} • ${rt.category} • ${rt.frequency}',
                        style: const TextStyle(color: Colors.white54),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.play_arrow,
                              color: Colors.green,
                            ),
                            onPressed: rt.id != null
                                ? () => toggleRecurringTransactionStatus(
                                    rt.id!,
                                    true,
                                  )
                                : null,
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: rt.id != null
                                ? () => _showDeleteRecurringConfirmation(rt.id!)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ],
            ),

          // Empty State
          if (recurringTransactions.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.repeat, size: 80, color: Colors.grey[700]),
                    const SizedBox(height: 20),
                    const Text(
                      'No Recurring Transactions',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Add monthly bills, subscriptions, or regular payments',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white38, fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _showAddRecurringTransactionDialog,
                      child: const Text('Add Your First Recurring Transaction'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showAddRecurringTransactionDialog() {
    final titleController = TextEditingController();
    final amountController = TextEditingController();
    String selectedCategory = 'Bills'; // Default to Bills category
    String selectedFrequency = 'Monthly';
    DateTime selectedStartDate = DateTime.now();
    bool autoDeduct = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            backgroundColor: Colors.grey[900],
            title: const Text(
              'Add Recurring Transaction',
              style: TextStyle(color: Colors.white),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Title (e.g., Rent, Gym)',
                      labelStyle: TextStyle(color: Colors.white70),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: amountController,
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      labelStyle: TextStyle(color: Colors.white70),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField(
                    value: selectedCategory,
                    dropdownColor: Colors.grey[850],
                    style: const TextStyle(color: Colors.white),
                    items: categories
                        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                        .toList(),
                    onChanged: (value) =>
                        setState(() => selectedCategory = value!),
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      labelStyle: TextStyle(color: Colors.white70),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField(
                    value: selectedFrequency,
                    dropdownColor: Colors.grey[850],
                    style: const TextStyle(color: Colors.white),
                    items:
                        [
                              'Weekly',
                              'Bi-weekly',
                              'Monthly',
                              'Quarterly',
                              'Yearly',
                            ]
                            .map(
                              (e) => DropdownMenuItem(value: e, child: Text(e)),
                            )
                            .toList(),
                    onChanged: (value) =>
                        setState(() => selectedFrequency = value!),
                    decoration: const InputDecoration(
                      labelText: 'Frequency',
                      labelStyle: TextStyle(color: Colors.white70),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: Colors.white30),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text(
                        'Start Date: ',
                        style: TextStyle(color: Colors.white70),
                      ),
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedStartDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                            builder: (context, child) {
                              return Theme(
                                data: ThemeData.dark().copyWith(
                                  colorScheme: const ColorScheme.dark(
                                    primary: Colors.orange,
                                    onPrimary: Colors.white,
                                    surface: Color(0xFF212121),
                                    onSurface: Colors.white,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() => selectedStartDate = picked);
                          }
                        },
                        child: Text(
                          DateFormat('MMM dd, yyyy').format(selectedStartDate),
                          style: const TextStyle(color: Colors.orange),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Checkbox(
                        value: autoDeduct,
                        onChanged: (value) =>
                            setState(() => autoDeduct = value!),
                        activeColor: Colors.orange,
                      ),
                      const Text(
                        'Auto-deduct on due date',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.orange),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                onPressed: () {
                  if (titleController.text.isEmpty ||
                      amountController.text.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please fill all fields')),
                    );
                    return;
                  }

                  addRecurringTransaction(
                    title: titleController.text,
                    amount: double.parse(amountController.text),
                    category: selectedCategory,
                    frequency: selectedFrequency,
                    startDate: selectedStartDate,
                    autoDeduct: autoDeduct,
                  );

                  Navigator.pop(context);
                },
                child: const Text('Add Recurring Transaction'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteRecurringConfirmation(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Delete Recurring Transaction',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Are you sure you want to delete this recurring transaction? This action cannot be undone.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.orange)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              deleteRecurringTransaction(id);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

// ================= ADD EXPENSE SHEET =================
class AddExpenseSheet extends StatefulWidget {
  final Function(String, double, String, {DateTime? dueDate}) addExpense;
  final Map<String, double> budgets;
  final List<Expense> expenses;
  final bool isEditing;
  final Expense? existingExpense;

  const AddExpenseSheet({
    required this.addExpense,
    required this.budgets,
    required this.expenses,
    this.isEditing = false,
    this.existingExpense,
    super.key,
  });

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final titleController = TextEditingController();
  final amountController = TextEditingController();
  String selectedCategory = 'Food';
  DateTime? selectedDue;

  @override
  void initState() {
    super.initState();
    if (widget.isEditing && widget.existingExpense != null) {
      titleController.text = widget.existingExpense!.title;
      amountController.text = widget.existingExpense!.amount.toString();
      selectedCategory = widget.existingExpense!.category;
      selectedDue = widget.existingExpense!.dueDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        top: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.isEditing ? 'Edit Expense' : 'Add Expense',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: titleController,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Title',
              labelStyle: TextStyle(color: Colors.white70),
              prefixIcon: Icon(Icons.title, color: Colors.orange),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white30),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: amountController,
            style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount',
              labelStyle: TextStyle(color: Colors.white70),
              prefixIcon: Icon(Icons.money, color: Colors.orange),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white30),
              ),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField(
            value: selectedCategory,
            dropdownColor: Colors.grey[850],
            style: const TextStyle(color: Colors.white),
            items: [
              'Food',
              'Travel',
              'Bills',
              'Shopping',
            ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
            onChanged: (value) => setState(() => selectedCategory = value!),
            decoration: const InputDecoration(
              labelText: 'Category',
              labelStyle: TextStyle(color: Colors.white70),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: Colors.white30),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                selectedDue == null
                    ? 'No due date'
                    : 'Due: ${DateFormat.yMMMd().format(selectedDue!)}',
                style: const TextStyle(color: Colors.white70),
              ),
              const Spacer(),
              TextButton(
                onPressed: pickDueDate,
                child: const Text(
                  'Select Due Date',
                  style: TextStyle(color: Colors.orange),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
            ),
            icon: const Icon(Icons.save),
            label: Text(widget.isEditing ? 'Update Expense' : 'Save Expense'),
            onPressed: () {
              if (titleController.text.isEmpty ||
                  amountController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill all fields')),
                );
                return;
              }

              double newExpenseAmount = double.parse(amountController.text);
              double categoryBudget = widget.budgets[selectedCategory] ?? 0;

              // Calculate current spending in this category (excluding the expense being edited)
              double currentSpending = widget.expenses
                  .where(
                    (e) =>
                        e.category == selectedCategory &&
                        (widget.isEditing
                            ? e.id != widget.existingExpense?.id
                            : true),
                  )
                  .fold(0.0, (sum, e) => sum + e.amount);

              // Check if adding this expense would exceed the budget
              double totalAfterExpense = currentSpending + newExpenseAmount;

              if (categoryBudget > 0 && totalAfterExpense > categoryBudget) {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    backgroundColor: Colors.grey[900],
                    title: Row(
                      children: const [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.red,
                          size: 30,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Budget Exceeded!',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'You cannot add this expense as it exceeds your budget for $selectedCategory.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.red.withOpacity(0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildBudgetRow(
                                'Budget Limit:',
                                'Rs ${categoryBudget.toStringAsFixed(2)}',
                              ),
                              const Divider(color: Colors.white24),
                              _buildBudgetRow(
                                'Current Spending:',
                                'Rs ${currentSpending.toStringAsFixed(2)}',
                              ),
                              const Divider(color: Colors.white24),
                              _buildBudgetRow(
                                'This Expense:',
                                'Rs ${newExpenseAmount.toStringAsFixed(2)}',
                                Colors.orange,
                              ),
                              const Divider(color: Colors.white24),
                              _buildBudgetRow(
                                'Would Total:',
                                'Rs ${totalAfterExpense.toStringAsFixed(2)}',
                                Colors.red,
                              ),
                              const SizedBox(height: 8),
                              _buildBudgetRow(
                                'Over Budget By:',
                                'Rs ${(totalAfterExpense - categoryBudget).toStringAsFixed(2)}',
                                Colors.red,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '💡 Tip: Review your budget or reduce the expense amount to stay within your limit.',
                          style: TextStyle(
                            color: Colors.orange[300],
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'OK',
                          style: TextStyle(color: Colors.orange, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                );
                return;
              }

              widget.addExpense(
                titleController.text,
                newExpenseAmount,
                selectedCategory,
                dueDate: selectedDue,
              );
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetRow(String label, String value, [Color? valueColor]) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  void pickDueDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDue ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Colors.orange,
              onPrimary: Colors.white,
              surface: Color(0xFF212121),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => selectedDue = picked);
  }
}
