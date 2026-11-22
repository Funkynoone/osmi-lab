import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/osmi_button.dart';
import 'materials_screen.dart';

class _FamilyData {
  final String name;
  final String imageName;
  const _FamilyData({required this.name, required this.imageName});
}

const _families = [
  _FamilyData(name: 'Fougère', imageName: 'fougere'),
  _FamilyData(name: 'Chypre', imageName: 'chypre'),
  _FamilyData(name: 'Amber', imageName: 'amber'),
];

class FamiliesScreen extends StatefulWidget {
  const FamiliesScreen({super.key});

  @override
  State<FamiliesScreen> createState() => _FamiliesScreenState();
}

class _FamiliesScreenState extends State<FamiliesScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_currentPage < _families.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    } else {
      Navigator.of(context).pushReplacement(fadeRoute(const MaterialsScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemCount: _families.length,
                itemBuilder: (ctx, i) => _FamilyPage(family: _families[i]),
              ),
            ),
            // Dot indicator + button
            Padding(
              padding: const EdgeInsets.fromLTRB(40, 16, 40, 40),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildDots(),
                  OsmiButton(
                    label: _currentPage < _families.length - 1
                        ? 'Next'
                        : 'Continue to Materials',
                    onPressed: _next,
                    style: OsmiButtonStyle.filled,
                    fontSize: 15,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDots() {
    return Row(
      children: List.generate(
        _families.length,
        (i) => SizedBox(
          width: 48,
          height: 48,
          child: GestureDetector(
            onTap: () => _pageController.animateToPage(
              i,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
            ),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: i == _currentPage ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _currentPage
                      ? AppColors.accent
                      : AppColors.neutral.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FamilyPage extends StatelessWidget {
  final _FamilyData family;
  const _FamilyPage({required this.family});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(60, 48, 60, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            family.name,
            style: AppTextStyles.headingGold(52),
          ),
          const SizedBox(height: 32),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/images/families/${family.imageName}.png',
                key: UniqueKey(),
                width: double.infinity,
                fit: BoxFit.contain,
                gaplessPlayback: false,
                errorBuilder: (_, __, ___) => Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBackground,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      family.name,
                      style: AppTextStyles.headingGold(40),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
