// widgets/bottom_search_bar.dart
import 'dart:ui';

import 'package:flutter/material.dart';

class BottomSearchBar extends StatelessWidget {
  final Size size;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final VoidCallback onFilterPressed;
  final int filteredConsultantsCount;
  final bool isFilterActive;
  final ValueChanged<String>? onSearchChanged;

  const BottomSearchBar({
    super.key,
    required this.size,
    required this.searchController,
    required this.searchFocusNode,
    required this.onFilterPressed,
    required this.filteredConsultantsCount,
    required this.isFilterActive,
    this.onSearchChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 04),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            height: size.height * 0.07, // Reduced from whatever it was (probably 80+)
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: Colors.deepPurple.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                // Search Field
                Expanded(
                  child: TextField(
                    controller: searchController,
                    focusNode: searchFocusNode,
                    onChanged: onSearchChanged,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search name & speciality..',
                      hintStyle: TextStyle(
                        fontFamily: 'Poppins',
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Image.asset(
                          "assets/images/basic-ui.png",
                          height: size.height * 0.02,
                          width: size.width * 0.05,
                          fit: BoxFit.contain,
                        ),
                      ),
                      prefixIconConstraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      suffixIcon: searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.clear,
                                color: Colors.deepPurple,
                                size: 20,
                              ),
                              onPressed: () {
                                searchController.clear();
                                FocusScope.of(context).unfocus();
                                onSearchChanged?.call('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 30,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(40),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Filter Button with Badge
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onFilterPressed,
                    borderRadius: BorderRadius.circular(100),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.deepPurple.withOpacity(0.08),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                            border: Border.all(
                              color: isFilterActive
                                  ? Colors.deepPurple.withOpacity(0.3)
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Icon(
                            Icons.filter_list_rounded,
                            size: 24,
                            color: isFilterActive
                                ? Colors.deepPurple
                                : Colors.grey.shade700,
                          ),
                        ),

                        if (filteredConsultantsCount > 0)
                          Positioned(
                            top: -1,
                            right: -4,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 400),
                              opacity: 1.0,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.deepPurple,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.deepPurple.withOpacity(
                                        0.35,
                                      ),
                                      blurRadius: 5,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  filteredConsultantsCount.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
