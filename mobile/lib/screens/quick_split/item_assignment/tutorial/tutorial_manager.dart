// Billington: Privacy-first receipt spliting
//     Copyright (C) 2025  Kruski Ko.
//     Email us: checkmateapp@duck.com

//     This program is free software: you can redistribute it and/or modify
//     it under the terms of the GNU General Public License as published by
//     the Free Software Foundation, either version 3 of the License, or
//     (at your option) any later version.

//     This program is distributed in the hope that it will be useful,
//     but WITHOUT ANY WARRANTY; without even the implied warranty of
//     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//     GNU General Public License for more details.

//     You should have received a copy of the GNU General Public License
//     along with this program.  If not, see <https://www.gnu.org/licenses/>.

import 'package:checks_frontend/database/database_provider.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'tutorial_overlay.dart';

class TutorialManager extends ChangeNotifier {
  bool _hasSeenTutorial = false;

  final String _tutorialPreferenceKey = 'has_seen_item_assignment_tutorial';

  final List<TutorialStep> tutorialSteps = [
    const TutorialStep(
      title: 'Expand Items',
      description: 'Tap any dish to see its splitting options!',
      icon: Icons.touch_app,
    ),
    const TutorialStep(
      title: 'One-Tap Magic',
      description: 'Tap a friend\'s avatar to instantly assign the whole item.',
      icon: Icons.person_outline,
    ),
    const TutorialStep(
      title: 'Share the Love',
      description:
          'Hit "Split Evenly" to share an item among everyone. Perfect for those shared nachos!',
      icon: Icons.groups_outlined,
    ),
    const TutorialStep(
      title: 'Precision Mode',
      description: '"Multi-Split" gives you the power for more precise splits!',
      icon: Icons.pie_chart,
    ),
    const TutorialStep(
      title: 'Birthday Surprise',
      description:
          'Hold down on an avatar to mark them as the birthday star! Their costs vanish and everyone else picks up the tab.',
      icon: Icons.cake,
    ),
  ];

  TutorialManager._();

  static Future<TutorialManager> create() async {
    final manager = TutorialManager._();
    await manager._loadTutorialState();
    return manager;
  }

  Future<void> _loadTutorialState() async {
    try {
      _hasSeenTutorial = await DatabaseProvider.db.hasTutorialBeenSeen(
        _tutorialPreferenceKey,
      );
    } catch (e) {
      debugPrint('Error loading tutorial state: $e');
      _hasSeenTutorial = false;
    }
  }

  Future<bool> saveTutorialState() async {
    try {
      await DatabaseProvider.db.markTutorialAsSeen(_tutorialPreferenceKey);
      _hasSeenTutorial = true;
      return true;
    } catch (e) {
      debugPrint('Error saving tutorial state: $e');
      return false;
    }
  }

  Future<void> showTutorial(BuildContext context) async {
    await saveTutorialState();
    if (context.mounted) {
      showTutorialOverlay(context, steps: tutorialSteps);
    }
  }

  Timer? _initTimer;

  void initializeWithDelay(
    BuildContext Function() contextProvider,
    bool mounted,
  ) {
    if (!_hasSeenTutorial) {
      _initTimer = Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          showTutorial(contextProvider());
        }
      });
    }
  }

  @override
  void dispose() {
    _initTimer?.cancel();
    // Don't call notifyListeners after disposing - it causes errors
    super.dispose();
  }
}
