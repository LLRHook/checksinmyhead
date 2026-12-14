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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TutorialOverlay extends StatefulWidget {
  final List<TutorialStep> steps;

  final VoidCallback onComplete;

  final bool showCloseButton;

  const TutorialOverlay({
    super.key,
    required this.steps,
    required this.onComplete,
    this.showCloseButton = true,
  });

  @override
  State<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends State<TutorialOverlay> {
  int _currentStep = 0;

  late PageController _pageController;

  double _progressValue = 0.0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _updateProgress();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _updateProgress() {
    setState(() {
      _progressValue = (_currentStep + 1) / widget.steps.length;
    });
  }

  void _nextStep() {
    HapticFeedback.lightImpact();

    if (_currentStep < widget.steps.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() {
        _currentStep++;
        _updateProgress();
      });
    } else {
      _close();
    }
  }

  // Returns to the previous tutorial step if not on first step
  void _previousStep() {
    HapticFeedback.lightImpact();

    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() {
        _currentStep--;
        _updateProgress();
      });
    }
  }

  void _close() {
    HapticFeedback.mediumImpact();
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final dialogBgColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final progressTextColor =
        brightness == Brightness.dark
            ? colorScheme.onSurface.withValues(alpha: .7)
            : Colors.grey[600];

    final closeButtonColor =
        brightness == Brightness.dark ? Colors.grey[500] : Colors.grey[400];

    final progressTrackColor =
        brightness == Brightness.dark
            ? colorScheme.surfaceContainerHighest
            : Colors.grey.shade200;

    final shadowColor =
        brightness == Brightness.dark
            ? Colors.black.withValues(alpha: .3)
            : Colors.black.withValues(alpha: .2);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Semi-transparent background
          GestureDetector(
            onTap: widget.showCloseButton ? _close : null,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .6),
              ),
            ),
          ),

          Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: dialogBgColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: shadowColor,
                    blurRadius: 20,
                    spreadRadius: 5,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Step ${_currentStep + 1} of ${widget.steps.length}',
                        style: TextStyle(
                          fontSize: 14,
                          color: progressTextColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const Spacer(),

                      // Percentage indicator
                      Text(
                        '${(_progressValue * 100).toInt()}%',
                        style: TextStyle(
                          fontSize: 14,
                          color: colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(width: 10),

                      if (widget.showCloseButton)
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _close,
                            child: Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: Icon(
                                Icons.close,
                                color: closeButtonColor,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),

                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: (_currentStep) / widget.steps.length,
                      end: _progressValue,
                    ),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    builder:
                        (context, value, _) => Padding(
                          padding: const EdgeInsets.only(
                            top: 8.0,
                            bottom: 20.0,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: value,
                              backgroundColor: progressTrackColor,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colorScheme.primary,
                              ),
                              minHeight: 6,
                            ),
                          ),
                        ),
                  ),

                  SizedBox(
                    height: 220, // Fixed height to prevent layout shifts
                    child: PageView.builder(
                      controller: _pageController,
                      physics:
                          const NeverScrollableScrollPhysics(), // Disable swiping
                      itemCount: widget.steps.length,
                      onPageChanged: (index) {
                        setState(() {
                          _currentStep = index;
                          _updateProgress();
                        });
                      },
                      itemBuilder: (context, index) {
                        final step = widget.steps[index];
                        return _buildStepContent(step, colorScheme, brightness);
                      },
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_currentStep > 0)
                        OutlinedButton(
                          onPressed: _previousStep,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colorScheme.primary,
                            side: BorderSide(
                              color: colorScheme.primary.withValues(alpha: .5),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(Icons.arrow_back_ios_new, size: 16),
                              SizedBox(width: 8),
                              Text('Back'),
                            ],
                          ),
                        )
                      else
                        const SizedBox.shrink(),

                      ElevatedButton(
                        onPressed: _nextStep,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor:
                              brightness == Brightness.dark
                                  ? Colors.black.withValues(
                                    alpha: 0.9,
                                  ) // Better contrast in dark mode
                                  : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 12,
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _currentStep < widget.steps.length - 1
                                  ? 'Next'
                                  : 'Got It!',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              _currentStep < widget.steps.length - 1
                                  ? Icons.arrow_forward_ios
                                  : Icons.check,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent(
    TutorialStep step,
    ColorScheme colorScheme,
    Brightness brightness,
  ) {
    final titleColor = colorScheme.onSurface;
    final descriptionColor =
        brightness == Brightness.dark
            ? colorScheme.onSurface.withValues(alpha: .9)
            : colorScheme.onSurface;

    final iconBgColor = colorScheme.primary.withValues(
      alpha: brightness == Brightness.dark ? 0.2 : 0.1,
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                  boxShadow: [],
                ),
                child: Icon(step.icon, color: colorScheme.primary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  step.title,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                    color: titleColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Text(
            step.description,
            style: TextStyle(
              fontSize: 16,
              height: 1.5,
              letterSpacing: 0.1,
              color: descriptionColor,
            ),
          ),
        ],
      ),
    );
  }
}

class TutorialStep {
  final String title;

  final String description;

  final IconData icon;

  const TutorialStep({
    required this.title,
    required this.description,
    required this.icon,
  });
}

void showTutorialOverlay(
  BuildContext context, {
  required List<TutorialStep> steps,
}) {
  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutorial',
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) {
      return TutorialOverlay(
        steps: steps,
        onComplete: () => Navigator.of(context).pop(),
        showCloseButton: true,
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}
