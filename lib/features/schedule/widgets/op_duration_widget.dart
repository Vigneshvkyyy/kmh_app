import 'package:flutter/material.dart';

class GridDropdownDuration extends StatelessWidget {
  final String selectedValue;
  final Function(String) onChanged;

  const GridDropdownDuration({
    super.key,
    required this.selectedValue,
    required this.onChanged,
  });

  List<String> get dropdownDuration => List.generate(32, (index) {
    int totalMinutes = (index + 1) * 15;

    if (totalMinutes < 60) {
      return '$totalMinutes Min';
    }

    int hours = totalMinutes ~/ 60;
    int minutes = totalMinutes % 60;

    if (minutes == 0) {
      return '${hours.toString().padLeft(2, '0')} Hrs';
    } else {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')} hr';
    }
  });

  void _openDropdownPopup(BuildContext context) async {
    String? result = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (context) {
        final screenHeight = MediaQuery.of(context).size.height;
        final dialogMaxHeight = screenHeight * 0.6;

        return Dialog(
          insetPadding: const EdgeInsets.all(40),
          backgroundColor: Colors.transparent, // Changed to transparent
          elevation: 0,
          child: AnimatedBuilder(
            animation: ModalRoute.of(context)!.animation!,
            builder: (context, child) {
              // Get the animation from the route
              final animation = ModalRoute.of(context)!.animation!;

              // Combined animations
              final slideAnimation =
                  Tween<Offset>(
                    begin: const Offset(0, 0.2),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  );

              final scaleAnimation = Tween<double>(begin: 0.95, end: 1.0)
                  .animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutBack,
                    ),
                  );

              final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeInOut),
              );

              return Transform.translate(
                offset: slideAnimation.value,
                child: Transform.scale(
                  scale: scaleAnimation.value,
                  child: Opacity(
                    opacity: fadeAnimation.value,
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: dialogMaxHeight),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: GridView.builder(
                            shrinkWrap: true,
                            itemCount: dropdownDuration.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 4,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 2.4,
                                ),
                            itemBuilder: (context, index) {
                              final val = dropdownDuration[index];
                              final isSelected = val == selectedValue;
                              return _buildGridItem(context, val, isSelected);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );

    if (result != null && result != selectedValue) {
      onChanged(result);
    }
  }

  Widget _buildGridItem(BuildContext context, String val, bool isSelected) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(val),
        borderRadius: BorderRadius.circular(6),
        splashColor: Theme.of(context).primaryColor.withOpacity(0.2),
        highlightColor: Theme.of(context).primaryColor.withOpacity(0.1),
        child: Ink(
          decoration: BoxDecoration(
            color: isSelected
                ? Theme.of(context).primaryColor.withOpacity(0.08)
                : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected
                  ? Theme.of(context).primaryColor
                  : Colors.grey.shade300,
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(
            val,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected
                  ? Theme.of(context).primaryColor
                  : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return GestureDetector(
      onTap: () => _openDropdownPopup(context),
      child: Container(
        width: size.width,
        height: size.height * 0.07,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.15),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              selectedValue,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            SizedBox(
              height: 20,
              width: 29,
              child: Image.asset(
                "assets/images/sand-clock.png",
                fit: BoxFit.contain,
                color: Colors.grey.shade600, // makes it scale nicely
              ),
            ),
          ],
        ),
      ),
    );
  }
}
