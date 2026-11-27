import 'package:material_ui/material_ui.dart';

import 'income_page.dart';
import 'my_docs_page.dart';
import 'orders_page.dart';
import 'parts_page.dart';
import 'profile_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final GlobalKey<OrdersPageState> _ordersKey = GlobalKey<OrdersPageState>();
  final GlobalKey<MyDocsPageState> _docsKey = GlobalKey<MyDocsPageState>();
  final GlobalKey<IncomePageState> _incomeKey = GlobalKey<IncomePageState>();

  void _openDocs() {
    setState(() => _index = 2);
    _docsKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          OrdersPage(key: _ordersKey),
          PartsPage(onOpenDocs: _openDocs),
          MyDocsPage(key: _docsKey),
          IncomePage(key: _incomeKey),
          const ProfilePage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (i) {
          setState(() => _index = i);
          if (i == 0) {
            _ordersKey.currentState?.reload();
          }
          if (i == 2) {
            _docsKey.currentState?.reload();
          }
          if (i == 3) {
            _incomeKey.currentState?.reload();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: '工单',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: '领料',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: '我的单据',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: '收入',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
