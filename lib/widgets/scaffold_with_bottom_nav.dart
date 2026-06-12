import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../config/app_config.dart';
import '../utils/route_utils.dart';
import '../utils/huge_icon_resolver.dart';
import 'dynamic_widget_builder.dart';

class ScaffoldWithBottomNav extends StatefulWidget {
  final AppConfig config;
  final String routePath;
  final Map<String, String> parameters;
  final List<dynamic> bottomNavItems;

  const ScaffoldWithBottomNav({
    super.key,
    required this.config,
    required this.routePath,
    required this.parameters,
    required this.bottomNavItems,
  });

  @override
  State<ScaffoldWithBottomNav> createState() => _ScaffoldWithBottomNavState();
}

class _ScaffoldWithBottomNavState extends State<ScaffoldWithBottomNav> {
  late int _selectedIndex;
  late List<Map<String, dynamic>> _navItems;

  @override
  void initState() {
    super.initState();
    _navItems = widget.bottomNavItems
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    _selectedIndex = _indexForRoute(widget.routePath);
  }

  @override
  void didUpdateWidget(ScaffoldWithBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (RouteUtils.pathOnly(oldWidget.routePath) !=
        RouteUtils.pathOnly(widget.routePath)) {
      _selectedIndex = _indexForRoute(widget.routePath);
    }
  }

  int _indexForRoute(String routePath) {
    final normalized = RouteUtils.pathOnly(routePath);
    final index = _navItems.indexWhere(
      (item) => RouteUtils.pathOnly(item['route'] as String) == normalized,
    );
    return index == -1 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) {
    final routePath = RouteUtils.pathOnly(widget.routePath);
    final routeConfig = widget.config.getRoute(routePath);
    if (routeConfig == null) {
      return const Scaffold(body: Center(child: Text('Route not found')));
    }

    final screenJson = routeConfig['screen'] as Map<String, dynamic>;

    return Scaffold(
      body: DynamicWidgetBuilder.build(
        screenJson,
        context,
        widget.config,
        widget.parameters,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        items: _navItems.map((item) {
          return BottomNavigationBarItem(
            icon: HugeIconResolver.build(context, item['icon'] as String?),
            label: item['label'],
          );
        }).toList(),
        onTap: (index) {
          context.go(_navItems[index]['route'] as String);
        },
      ),
    );
  }
}
