import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/services/food_recognition_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_data_provider.dart';
import '../../providers/auth_provider.dart';

class CaloriesScreen extends StatefulWidget {
  const CaloriesScreen({super.key});

  @override
  State<CaloriesScreen> createState() => _CaloriesScreenState();
}

class _CaloriesScreenState extends State<CaloriesScreen> {
  final _item = TextEditingController();
  final _calories = TextEditingController();
  final _picker = ImagePicker();
  final _scanner = FoodRecognitionService();
  int _refresh = 0;
  bool _isScanning = false;
  bool _showProgress = false;

  static const _proteinGoal = 168;
  static const _carbsGoal = 370;
  static const _fatGoal = 81;

  @override
  void dispose() {
    _item.dispose();
    _calories.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFFAFBFA),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _ScanFab(
        isScanning: _isScanning,
        onPressed: _isScanning ? null : _showScanSheet,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => setState(() => _refresh++),
          child: FutureBuilder<_CalorieModel>(
            key: ValueKey(_refresh),
            future: _load(data, auth),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const _LoadingList();
              }

              final model = snap.data!;
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 128),
                children: [
                  _TopBar(
                    dateLabel: DateFormat('Today, d MMM').format(DateTime.now()),
                  ),
                  const SizedBox(height: 18),
                  const _WeekStrip(),
                  const SizedBox(height: 26),
                  _ViewSwitch(
                    showProgress: _showProgress,
                    onChanged: (value) => setState(() => _showProgress = value),
                  ),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    child: _showProgress
                        ? _ProgressView(model: model)
                        : _DiaryView(
                            model: model,
                            itemController: _item,
                            calorieController: _calories,
                            onManualAdd: () => _addManualFood(data),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<_CalorieModel> _load(AppDataProvider data, AuthProvider auth) async {
    final today = DateTime.now();
    final day = DateFormat('yyyy-MM-dd').format(today);
    final goal = await auth.getCalorieGoal() ?? 2000;
    final consumed = await data.caloriesForDay(day);
    final logs = await data.foodForDay(day);
    final weekDays = List.generate(
      7,
      (index) => today.subtract(Duration(days: 6 - index)),
    );
    final weekCalories = <int>[];
    for (final date in weekDays) {
      final formatted = DateFormat('yyyy-MM-dd').format(date);
      weekCalories.add(await data.caloriesForDay(formatted));
    }

    final estimatedProtein = (consumed * 0.25 / 4).round();
    final estimatedCarbs = (consumed * 0.48 / 4).round();
    final estimatedFat = (consumed * 0.27 / 9).round();

    return _CalorieModel(
      goal: goal,
      consumed: consumed,
      logs: logs,
      weekDays: weekDays,
      weekCalories: weekCalories,
      protein: estimatedProtein,
      carbs: estimatedCarbs,
      fat: estimatedFat,
    );
  }

  Future<void> _addManualFood(AppDataProvider data) async {
    final calories = int.tryParse(_calories.text.trim());
    final name = _item.text.trim();
    if (name.isEmpty || calories == null || calories <= 0) {
      _showMessage('Add a food name and valid calories.');
      return;
    }

    await data.logFood(name, calories);
    _item.clear();
    _calories.clear();
    setState(() => _refresh++);
  }

  Future<void> _showScanSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.45,
              children: [
                _ScanOption(
                  icon: Icons.camera_alt_rounded,
                  label: 'Scan Meal',
                  onTap: () {
                    Navigator.pop(context);
                    _pickAndScan(ImageSource.camera);
                  },
                ),
                _ScanOption(
                  icon: Icons.image_rounded,
                  label: 'Gallery',
                  onTap: () {
                    Navigator.pop(context);
                    _pickAndScan(ImageSource.gallery);
                  },
                ),
                _ScanOption(
                  icon: Icons.menu_book_rounded,
                  label: 'Food database',
                  onTap: () {
                    Navigator.pop(context);
                    _showMessage('Food database is coming soon.');
                  },
                ),
                _ScanOption(
                  icon: Icons.favorite_rounded,
                  label: 'Favorites',
                  onTap: () {
                    Navigator.pop(context);
                    _showMessage('Favorites are coming soon.');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickAndScan(ImageSource source) async {
    final data = context.read<AppDataProvider>();
    final image = await _picker.pickImage(
      source: source,
      imageQuality: 82,
      maxWidth: 1600,
    );
    if (image == null) return;

    setState(() => _isScanning = true);
    try {
      final result = await _scanner.analyzeImage(image.path);
      if (!mounted) return;
      await _showScanResult(data, result);
    } on FoodRecognitionException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Unable to confidently identify food. Please try again.');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _showScanResult(
    AppDataProvider data,
    FoodScanResult result,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.label?.isNotEmpty == true ? result.label! : 'Scanned meal',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 14),
                _TotalCaloriesCard(total: result.totalCalories),
                const SizedBox(height: 14),
                Text(
                  'Ingredients found',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: result.items.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _ScanResultTile(item: result.items[index]);
                    },
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF70D64B),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () async {
                      for (final item in result.items) {
                        await data.logFood(item.name, item.calories, null, 'scan');
                      }
                      if (context.mounted) Navigator.pop(context);
                      setState(() => _refresh++);
                    },
                    child: const Text('Add to diary'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _CalorieModel {
  const _CalorieModel({
    required this.goal,
    required this.consumed,
    required this.logs,
    required this.weekDays,
    required this.weekCalories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final int goal;
  final int consumed;
  final List<Map<String, dynamic>> logs;
  final List<DateTime> weekDays;
  final List<int> weekCalories;
  final int protein;
  final int carbs;
  final int fat;

  int get left => goal - consumed;
  double get progress => goal <= 0 ? 0 : (consumed / goal).clamp(0.0, 1.0);
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: const [
        SizedBox(height: 220),
        Center(child: CircularProgressIndicator()),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.dateLabel});

  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (Navigator.of(context).canPop())
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        Expanded(
          child: Text(
            dateLabel,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: _softShadow,
          ),
          child: const Row(
            children: [
              Icon(Icons.local_fire_department_rounded, color: AppColors.slate),
              SizedBox(width: 5),
              Text('0', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip();

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = today.subtract(Duration(days: today.weekday % 7));
    final days = List.generate(7, (index) => start.add(Duration(days: index)));

    return Row(
      children: days.map((day) {
        final isToday = DateUtils.isSameDay(day, today);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _DayChip(day: day, selected: isToday),
          ),
        );
      }).toList(),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.selected,
  });

  final DateTime day;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFEFF9EA) : Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: selected ? const Color(0xFF70D64B) : Colors.transparent,
          width: 2,
        ),
        boxShadow: _softShadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat('E').format(day),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.slate,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 5),
          Text(
            DateFormat('d').format(day),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
        ],
      ),
    );
  }
}

class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({
    required this.showProgress,
    required this.onChanged,
  });

  final bool showProgress;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment(
          value: false,
          icon: Icon(Icons.restaurant_menu_rounded),
          label: Text('Diary'),
        ),
        ButtonSegment(
          value: true,
          icon: Icon(Icons.grid_view_rounded),
          label: Text('Progress'),
        ),
      ],
      selected: {showProgress},
      onSelectionChanged: (value) => onChanged(value.first),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Color(0xFFEFF9EA)
              : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Color(0xFF55BE3A)
              : AppColors.slate,
        ),
      ),
    );
  }
}

class _DiaryView extends StatelessWidget {
  const _DiaryView({
    required this.model,
    required this.itemController,
    required this.calorieController,
    required this.onManualAdd,
  });

  final _CalorieModel model;
  final TextEditingController itemController;
  final TextEditingController calorieController;
  final VoidCallback onManualAdd;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('diary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Calories intake',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 12),
        _SummaryCard(model: model),
        const SizedBox(height: 22),
        _ManualAddCard(
          itemController: itemController,
          calorieController: calorieController,
          onAdd: onManualAdd,
        ),
        const SizedBox(height: 22),
        Text(
          'Today\'s food log',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 12),
        if (model.logs.isEmpty)
          const _EmptyLog()
        else
          ...model.logs.map((log) => _FoodLogCard(log: log)),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.model});

  final _CalorieModel model;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: _softShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricBlock(
                  value: '${model.consumed}',
                  label: 'Eaten',
                ),
              ),
              Expanded(
                child: SizedBox(
                  height: 116,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        height: 104,
                        width: 104,
                        child: CircularProgressIndicator(
                          value: model.progress,
                          strokeWidth: 12,
                          strokeCap: StrokeCap.round,
                          backgroundColor: const Color(0xFFE8E8E8),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF70D64B),
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${model.left.clamp(0, 99999)}',
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                          Text(
                            model.left >= 0 ? 'Left' : 'Over',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _MetricBlock(
                  value: '${model.goal}',
                  label: 'Goal',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MacroBar(
                  label: 'Protein',
                  value: model.protein,
                  goal: _CaloriesScreenState._proteinGoal,
                  icon: Icons.scatter_plot_rounded,
                  color: const Color(0xFFFF4D1F),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroBar(
                  label: 'Carbs',
                  value: model.carbs,
                  goal: _CaloriesScreenState._carbsGoal,
                  icon: Icons.grain_rounded,
                  color: const Color(0xFFFFE31B),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MacroBar(
                  label: 'Fats',
                  value: model.fat,
                  goal: _CaloriesScreenState._fatGoal,
                  icon: Icons.water_drop_rounded,
                  color: const Color(0xFFFFA21C),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricBlock extends StatelessWidget {
  const _MetricBlock({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.label,
    required this.value,
    required this.goal,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final int goal;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = goal == 0 ? 0.0 : (value / goal).clamp(0.0, 1.0);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 17),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: progress,
            backgroundColor: const Color(0xFFEFEFEF),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$value',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              TextSpan(text: '/${goal}g'),
            ],
          ),
        ),
      ],
    );
  }
}

class _ManualAddCard extends StatelessWidget {
  const _ManualAddCard({
    required this.itemController,
    required this.calorieController,
    required this.onAdd,
  });

  final TextEditingController itemController;
  final TextEditingController calorieController;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: _softShadow,
      ),
      child: Column(
        children: [
          TextField(
            controller: itemController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Food or snack',
              prefixIcon: Icon(Icons.restaurant_rounded),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: calorieController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Calories',
                    prefixIcon: Icon(Icons.local_fire_department_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyLog extends StatelessWidget {
  const _EmptyLog();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 52, horizontal: 18),
      child: Column(
        children: [
          Icon(
            Icons.keyboard_double_arrow_down_rounded,
            color: const Color(0xFF70D64B).withValues(alpha: 0.82),
            size: 54,
          ),
          const SizedBox(height: 8),
          Text(
            'You haven\'t uploaded any food',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 5),
          Text(
            'Tap Scan Food or add today\'s meal manually.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.slate,
                ),
          ),
        ],
      ),
    );
  }
}

class _FoodLogCard extends StatelessWidget {
  const _FoodLogCard({required this.log});

  final Map<String, dynamic> log;

  @override
  Widget build(BuildContext context) {
    final source = log['source'] as String? ?? 'manual';
    final loggedAt = log['logged_at'] as String?;
    final time = loggedAt == null
        ? 'Today'
        : DateFormat('h:mm a').format(DateTime.parse(loggedAt).toLocal());

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: _softShadow,
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: source == 'scan'
                  ? const Color(0xFFEFF9EA)
                  : AppColors.sky,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              source == 'scan'
                  ? Icons.document_scanner_rounded
                  : Icons.restaurant_rounded,
              color: source == 'scan' ? const Color(0xFF55BE3A) : AppColors.violet,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log['item_name'] as String,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 3),
                Text(
                  source == 'scan' ? 'AI scan at $time' : 'Added at $time',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.slate,
                      ),
                ),
              ],
            ),
          ),
          Text(
            '${log['calories']} kcal',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
        ],
      ),
    );
  }
}

class _ProgressView extends StatelessWidget {
  const _ProgressView({required this.model});

  final _CalorieModel model;

  @override
  Widget build(BuildContext context) {
    final average = model.weekCalories.isEmpty
        ? 0
        : (model.weekCalories.reduce((a, b) => a + b) / model.weekCalories.length)
            .round();

    return Column(
      key: const ValueKey('progress'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Progress',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 14),
        Container(
          height: 310,
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE6E6E6)),
          ),
          child: Column(
            children: [
              Text(
                'The average rate: $average kcal',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: (model.goal + 600).clamp(2600, 4200).toDouble(),
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: 400,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: Colors.black.withValues(alpha: 0.34),
                        dashArray: [7, 6],
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(
                      show: true,
                      border: Border(
                        left: BorderSide(color: Colors.black.withValues(alpha: 0.55)),
                        bottom: BorderSide(color: Colors.black.withValues(alpha: 0.55)),
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 38,
                          interval: 400,
                          getTitlesWidget: (value, _) => Text(
                            value == 0 ? 'Kcal' : value.round().toString(),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 36,
                          getTitlesWidget: (value, _) {
                            final index = value.round();
                            if (index < 0 || index >= model.weekDays.length) {
                              return const SizedBox.shrink();
                            }
                            final day = model.weekDays[index];
                            final isToday = DateUtils.isSameDay(day, DateTime.now());
                            return Text(
                              '${isToday ? 'Today' : DateFormat('E').format(day)}\n${DateFormat('d').format(day)}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11),
                            );
                          },
                        ),
                      ),
                    ),
                    extraLinesData: ExtraLinesData(
                      horizontalLines: [
                        HorizontalLine(
                          y: model.goal.toDouble(),
                          color: AppColors.coral,
                          strokeWidth: 1.5,
                          dashArray: [7, 5],
                          label: HorizontalLineLabel(
                            show: true,
                            alignment: Alignment.topRight,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            labelResolver: (_) => 'Goal\n${model.goal} kcal',
                          ),
                        ),
                      ],
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [
                          for (var i = 0; i < model.weekCalories.length; i++)
                            FlSpot(i.toDouble(), model.weekCalories[i].toDouble()),
                        ],
                        isCurved: true,
                        color: const Color(0xFF70D64B),
                        barWidth: 4,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: const Color(0xFF70D64B).withValues(alpha: 0.10),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _MacroTrend(
          title: 'Protein',
          value: model.protein,
          goal: _CaloriesScreenState._proteinGoal,
          color: const Color(0xFF5CA9E6),
        ),
        const SizedBox(height: 18),
        _MacroTrend(
          title: 'Carbs',
          value: model.carbs,
          goal: _CaloriesScreenState._carbsGoal,
          color: const Color(0xFF70D64B),
        ),
      ],
    );
  }
}

class _MacroTrend extends StatelessWidget {
  const _MacroTrend({
    required this.title,
    required this.value,
    required this.goal,
    required this.color,
  });

  final String title;
  final int value;
  final int goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = goal == 0 ? 0.0 : (value / goal).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
        ),
        const SizedBox(height: 18),
        Container(
          height: 130,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.center,
                  child: Container(height: 2, color: color.withValues(alpha: 0.35)),
                ),
              ),
              FractionallySizedBox(
                widthFactor: progress,
                child: Container(height: 3, color: color),
              ),
              Align(
                alignment: Alignment(progress * 2 - 1, 0),
                child: Container(
                  height: 22,
                  width: 22,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 3),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                bottom: 8,
                child: Text('$value g'),
              ),
              Positioned(
                right: 0,
                bottom: 8,
                child: Text('$goal g'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScanFab extends StatelessWidget {
  const _ScanFab({
    required this.isScanning,
    required this.onPressed,
  });

  final bool isScanning;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      width: 86,
      child: FloatingActionButton(
        elevation: 12,
        backgroundColor: const Color(0xFF70D64B),
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        onPressed: onPressed,
        tooltip: 'Scan Food',
        child: isScanning
            ? const SizedBox(
                height: 28,
                width: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_rounded, size: 46),
      ),
    );
  }
}

class _ScanOption extends StatelessWidget {
  const _ScanOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFEFEFE),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF70D64B), size: 38),
            const SizedBox(height: 10),
            Text(
              label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalCaloriesCard extends StatelessWidget {
  const _TotalCaloriesCard({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _softShadow,
      ),
      child: Row(
        children: [
          Text(
            'Calories',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          Text(
            '$total kcal',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.edit_rounded, color: Color(0xFFD7D7D7)),
        ],
      ),
    );
  }
}

class _ScanResultTile extends StatelessWidget {
  const _ScanResultTile({required this.item});

  final FoodScanItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: _softShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              const Icon(Icons.check_circle_rounded, color: Color(0xFF70D64B)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _NutrientPill(
                icon: Icons.local_fire_department_rounded,
                label: '${item.calories} kcal',
                color: const Color(0xFFFF4D1F),
              ),
              _NutrientPill(
                icon: Icons.scatter_plot_rounded,
                label: '${item.proteinGrams ?? 0} g',
                color: const Color(0xFFFF4D1F),
              ),
              _NutrientPill(
                icon: Icons.water_drop_rounded,
                label: '${item.fatGrams ?? 0} g',
                color: const Color(0xFFFFA21C),
              ),
              _NutrientPill(
                icon: Icons.grain_rounded,
                label: '${item.carbsGrams ?? 0} g',
                color: const Color(0xFFFFE31B),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NutrientPill extends StatelessWidget {
  const _NutrientPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

final _softShadow = [
  BoxShadow(
    color: Colors.black.withValues(alpha: 0.06),
    blurRadius: 18,
    offset: const Offset(0, 8),
  ),
];
