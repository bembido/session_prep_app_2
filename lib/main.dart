import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:session_2/firebase_config.dart';

void main() {
  runApp(const SessionPrepApp());
}

const String _firebaseBaseUrl =
    FirebaseConfig.dataBaseUrl;
const int _recentUsersLimit = 20;

Future<void> _registerUser(String name) async {
  final uri = Uri.parse('$_firebaseBaseUrl/users.json');
  final payload = jsonEncode({
    'name': name,
    'timestamp': DateTime.now().millisecondsSinceEpoch,
  });

  final response = await http.post(
    uri,
    headers: {'Content-Type': 'application/json'},
    body: payload,
  );

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Failed to save user');
  }
}

Future<List<UserEntry>> _fetchRecentUsers() async {
  final uri = Uri.parse('$_firebaseBaseUrl/users.json').replace(
    queryParameters: {
      'orderBy': '"timestamp"',
      'limitToLast': '$_recentUsersLimit',
    },
  );
  final response = await http.get(uri);

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception('Failed to load users');
  }

  if (response.body == 'null') {
    return [];
  }

  final data = jsonDecode(response.body);
  if (data is! Map<String, dynamic>) {
    return [];
  }

  final users = <UserEntry>[];
  for (final entry in data.values) {
    if (entry is! Map) {
      continue;
    }
    final name = entry['name']?.toString().trim();
    final rawTimestamp = entry['timestamp'];
    final timestamp = rawTimestamp is num
        ? rawTimestamp.toInt()
        : int.tryParse(rawTimestamp?.toString() ?? '');
    if (name == null || name.isEmpty || timestamp == null) {
      continue;
    }
    users.add(UserEntry(name: name, timestamp: timestamp));
  }

  users.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return users;
}

class SessionPrepApp extends StatelessWidget {
  const SessionPrepApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Session Prep',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFFF5F3EE),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F766E),
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
      ),
      home: const NameEntryPage(),
    );
  }
}

class NameEntryPage extends StatefulWidget {
  const NameEntryPage({super.key});

  @override
  State<NameEntryPage> createState() => _NameEntryPageState();
}

class _NameEntryPageState extends State<NameEntryPage> {
  final TextEditingController _nameController = TextEditingController();
  late Future<List<UserEntry>> _recentUsersFuture;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _recentUsersFuture = _fetchRecentUsers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _startQuiz() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await _registerUser(name);
      if (!mounted) {
        return;
      }
      _nameController.clear();
      _recentUsersFuture = _fetchRecentUsers();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => QuestionPage(userName: name),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to save your name.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _refreshUsers() {
    setState(() {
      _recentUsersFuture = _fetchRecentUsers();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Prep'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFEFF6FF),
              Color(0xFFF9F6F1),
              Color(0xFFFDE68A),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Enter your name',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameController,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _startQuiz(),
                      decoration: InputDecoration(
                        hintText: 'Your name',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _isSubmitting ? null : _startQuiz,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        _isSubmitting ? 'Starting...' : 'Start questions',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Recent users',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _refreshUsers,
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<UserEntry>>(
                      future: _recentUsersFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }

                        if (snapshot.hasError) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('Failed to load users.'),
                          );
                        }

                        final users = snapshot.data ?? [];
                        if (users.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('No users yet.'),
                          );
                        }

                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: users.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 18),
                          itemBuilder: (context, index) {
                            final user = users[index];
                            return Row(
                              children: [
                                const Icon(Icons.person_outline, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    user.name,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuestionPage extends StatefulWidget {
  const QuestionPage({super.key, required this.userName});

  final String userName;

  @override
  State<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<QuestionPage> {
  static const int _questionBatchSize = 30;
  final Random _random = Random();
  final List<Question> _allQuestions = [];
  final List<Question> _questions = [];
  int _currentIndex = 0;
  List<OptionItem> _shuffledOptions = [];
  String? _selectedKey;
  String _displayAnswerKey = '';
  int _correctCount = 0;
  int _answeredCount = 0;
  bool _isLoading = true;
  bool _isComplete = false;
  bool _isSubmitted = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final jsonString =
          await rootBundle.loadString('assets/PM06_questions_with_answers.json');
      final data = jsonDecode(jsonString) as Map<String, dynamic>;
      final questionsRaw = data['questions'] as List<dynamic>? ?? [];
      _allQuestions
        ..clear()
        ..addAll(
          questionsRaw
              .map((item) => Question.fromJson(item as Map<String, dynamic>))
              .where((question) => question.options.isNotEmpty),
        );

      if (_allQuestions.isNotEmpty) {
        _selectRandomQuestions();
      }
    } catch (error) {
      _errorMessage = 'Failed to load questions.';
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = false;
    });
  }

  void _setQuestion(int index) {
    if (_questions.isEmpty) {
      return;
    }

    final question = _questions[index];
    final displayKeys = question.options.keys.toList()..sort();
    final entries = question.options.entries.toList()..shuffle(_random);
    final options = <OptionItem>[];
    String displayAnswerKey = '';

    for (var i = 0; i < entries.length && i < displayKeys.length; i++) {
      final entry = entries[i];
      final displayKey = displayKeys[i];
      options.add(OptionItem(displayKey, entry.value));
      if (entry.key == question.answerKey) {
        displayAnswerKey = displayKey;
      }
    }

    if (displayAnswerKey.isEmpty && options.isNotEmpty) {
      displayAnswerKey = options.first.key;
    }

    _shuffledOptions = options;
    _displayAnswerKey = displayAnswerKey;
    _selectedKey = null;
    _isSubmitted = false;
  }

  void _selectOption(String key) {
    if (_isSubmitted) {
      return;
    }

    setState(() {
      _selectedKey = key;
    });
  }

  void _submitAnswer() {
    if (_selectedKey == null || _isSubmitted) {
      return;
    }

    setState(() {
      _isSubmitted = true;
      _answeredCount++;
      if (_selectedKey == _displayAnswerKey) {
        _correctCount++;
      }
    });
  }

  void _selectRandomQuestions() {
    if (_allQuestions.isEmpty) {
      _questions.clear();
      return;
    }

    final pool = List<Question>.from(_allQuestions);
    pool.shuffle(_random);
    final count = min(_questionBatchSize, pool.length);
    _questions
      ..clear()
      ..addAll(pool.take(count));
    _currentIndex = 0;
    _correctCount = 0;
    _answeredCount = 0;
    _isComplete = false;
    _setQuestion(_currentIndex);
  }

  void _nextQuestion() {
    if (_questions.isEmpty || _isComplete || !_isSubmitted) {
      return;
    }

    if (_currentIndex + 1 >= _questions.length) {
      setState(() {
        _isComplete = true;
      });
      return;
    }

    setState(() {
      _currentIndex++;
      _setQuestion(_currentIndex);
    });
  }

  void _restartQuestions() {
    if (_allQuestions.isEmpty) {
      return;
    }

    setState(() {
      _selectRandomQuestions();
    });
  }

  Question get _currentQuestion => _questions[_currentIndex];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Prep'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFDE68A),
              Color(0xFFF8F7F4),
              Color(0xFFE0F2FE),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 40,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage ?? 'Failed to load questions.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadQuestions,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_questions.isEmpty) {
      return const Center(
        child: Text('No questions found.'),
      );
    }

    final question = _currentQuestion;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _HeaderCard(
          current: _currentIndex + 1,
          total: _questions.length,
          section: question.section,
          id: question.id,
          userName: widget.userName,
          correctCount: _correctCount,
          answeredCount: _answeredCount,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Random ${_questions.length} of ${_allQuestions.length} questions',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF475569),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _restartQuestions,
              icon: const Icon(Icons.shuffle),
              label: const Text('New 30'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _QuestionCard(
          question: question.text,
          options: _shuffledOptions,
          selectedKey: _selectedKey,
          answerKey: _displayAnswerKey,
          isSubmitted: _isSubmitted,
          onSelect: _selectOption,
        ),
        const SizedBox(height: 16),
        if (!_isSubmitted)
          ElevatedButton(
            onPressed: _selectedKey == null ? null : _submitAnswer,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F766E),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Submit answer'),
          ),
        if (_isSubmitted) ...[
          _AnswerCard(
            question: question,
            selectedKey: _selectedKey!,
            answerKey: _displayAnswerKey,
          ),
          const SizedBox(height: 16),
          if (_isComplete)
            _CompletionCard(
              onRestart: _restartQuestions,
              correctCount: _correctCount,
              totalCount: _questions.length,
            )
          else
            ElevatedButton(
              onPressed: _nextQuestion,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Next question'),
            ),
        ],
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.current,
    required this.total,
    required this.section,
    required this.id,
    required this.userName,
    required this.correctCount,
    required this.answeredCount,
  });

  final int current;
  final int total;
  final String section;
  final int id;
  final String userName;
  final int correctCount;
  final int answeredCount;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : current / total;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0F172A).withOpacity(0.08),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Question $current of $total',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (userName.isNotEmpty) _Tag(label: 'User: $userName'),
              _Tag(label: section.isEmpty ? 'Section: N/A' : 'Section: $section'),
              _Tag(label: 'ID: $id'),
              _Tag(label: 'Score: $correctCount/$answeredCount'),
              const _Tag(label: 'Random set'),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: const Color(0xFFE2E8F0),
              color: const Color(0xFF0F766E),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0F172A).withOpacity(0.08),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.options,
    required this.selectedKey,
    required this.answerKey,
    required this.isSubmitted,
    required this.onSelect,
  });

  final String question;
  final List<OptionItem> options;
  final String? selectedKey;
  final String answerKey;
  final bool isSubmitted;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0F172A).withOpacity(0.08),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          if (options.isEmpty)
            const Text('No options found.')
          else
            ...options.map(
              (option) => _OptionTile(
                option: option,
                selectedKey: selectedKey,
                answerKey: answerKey,
                isSubmitted: isSubmitted,
                onSelect: onSelect,
              ),
            ),
          const SizedBox(height: 8),
          if (!isSubmitted)
            Text(
              selectedKey == null
                  ? 'Select an option, then submit.'
                  : 'Tap Submit to check your answer.',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF475569),
              ),
            ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.selectedKey,
    required this.answerKey,
    required this.isSubmitted,
    required this.onSelect,
  });

  final OptionItem option;
  final String? selectedKey;
  final String answerKey;
  final bool isSubmitted;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedKey == option.key;
    final isCorrect = option.key == answerKey;

    Color borderColor = const Color(0xFF0F172A).withOpacity(0.12);
    Color fillColor = Colors.white;
    IconData? icon;
    Color? iconColor;

    if (isSubmitted) {
      if (isCorrect) {
        borderColor = const Color(0xFF16A34A);
        fillColor = const Color(0xFFE7F8EF);
        icon = Icons.check_circle;
        iconColor = const Color(0xFF16A34A);
      } else if (isSelected) {
        borderColor = const Color(0xFFDC2626);
        fillColor = const Color(0xFFFFE4E4);
        icon = Icons.cancel;
        iconColor = const Color(0xFFDC2626);
      }
    } else if (isSelected) {
      borderColor = const Color(0xFF0F766E);
      fillColor = const Color(0xFFE6FFFA);
    }

    return InkWell(
      onTap: isSubmitted ? null : () => onSelect(option.key),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OptionBadge(
              label: option.key,
              highlight: isSubmitted && isCorrect,
              error: isSubmitted && isSelected && !isCorrect,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                option.text,
                style: const TextStyle(fontSize: 15, height: 1.35),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, color: iconColor),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionBadge extends StatelessWidget {
  const _OptionBadge({
    required this.label,
    required this.highlight,
    required this.error,
  });

  final String label;
  final bool highlight;
  final bool error;

  @override
  Widget build(BuildContext context) {
    Color borderColor = const Color(0xFF0F172A).withOpacity(0.2);
    Color fillColor = const Color(0xFFF8FAFC);
    Color textColor = const Color(0xFF0F172A);

    if (highlight) {
      borderColor = const Color(0xFF16A34A);
      fillColor = const Color(0xFFE7F8EF);
      textColor = const Color(0xFF166534);
    } else if (error) {
      borderColor = const Color(0xFFDC2626);
      fillColor = const Color(0xFFFFE4E4);
      textColor = const Color(0xFF991B1B);
    }

    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1E293B),
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({
    required this.question,
    required this.selectedKey,
    required this.answerKey,
  });

  final Question question;
  final String selectedKey;
  final String answerKey;

  @override
  Widget build(BuildContext context) {
    final isCorrect = selectedKey == answerKey;
    final correctText =
        question.options[question.answerKey] ?? question.answerText;
    final borderColor =
        isCorrect ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    final fillColor =
        isCorrect ? const Color(0xFFE7F8EF) : const Color(0xFFFFE4E4);
    final title = isCorrect ? 'Correct!' : 'Not quite.';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: borderColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Correct answer: $answerKey. $correctText',
            style: const TextStyle(fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _CompletionCard extends StatelessWidget {
  const _CompletionCard({
    required this.onRestart,
    required this.correctCount,
    required this.totalCount,
  });

  final VoidCallback onRestart;
  final int correctCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0284C7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'All questions completed.',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0C4A6E),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Score: $correctCount / $totalCount',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pick a new set of 30 random questions.',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onRestart,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('New 30 questions'),
          ),
        ],
      ),
    );
  }
}

class UserEntry {
  const UserEntry({required this.name, required this.timestamp});

  final String name;
  final int timestamp;
}

class Question {
  const Question({
    required this.id,
    required this.section,
    required this.text,
    required this.options,
    required this.answerKey,
    required this.answerText,
  });

  final int id;
  final String section;
  final String text;
  final Map<String, String> options;
  final String answerKey;
  final String answerText;

  factory Question.fromJson(Map<String, dynamic> json) {
    final optionsRaw = json['options'] as Map<String, dynamic>? ?? {};
    final options = optionsRaw.map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    );

    return Question(
      id: (json['id'] as num?)?.toInt() ?? 0,
      section: json['section']?.toString() ?? '',
      text: json['question']?.toString() ?? '',
      options: options,
      answerKey: json['answer']?.toString() ?? '',
      answerText: json['answer_text']?.toString() ?? '',
    );
  }
}

class OptionItem {
  const OptionItem(this.key, this.text);

  final String key;
  final String text;
}
