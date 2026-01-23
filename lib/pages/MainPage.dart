import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:socialmedia/pages/ChatListPage.dart';
import 'package:socialmedia/components/notification_badge.dart';
import 'HomePage.dart';
import 'LoginPage.dart';
import 'MyProfilePage.dart';
import 'SearchPage.dart';
import 'package:socialmedia/services/chat_service.dart';

class MainPage extends StatelessWidget {
  const MainPage({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData && snapshot.data != null) {
          return _LoggedInTabMainPage(user: snapshot.data!);
        }

        return LoginPage();
      },
    );
  }
}

class _LoggedInTabMainPage extends StatefulWidget {
  final User user;

  const _LoggedInTabMainPage({required this.user});

  @override
  State<_LoggedInTabMainPage> createState() => _LoggedInTabMainPageState();
}

class _LoggedInTabMainPageState extends State<_LoggedInTabMainPage> {
  final ChatService _chatService = ChatService();
  int _unreadCount = 0;
  StreamSubscription<int>? _unreadSubscription;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _setupUnreadCountListener();
    _loadInitialUnreadCount();
  }

  Future<void> _loadInitialUnreadCount() async {
    try {
      final count = await _chatService.getTotalUnreadCount();
      if (mounted) {
        setState(() {
          _unreadCount = count;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading initial unread count: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _setupUnreadCountListener() {
    _unreadSubscription = _chatService.getTotalUnreadCountStream().listen(
          (int count) {
        if (mounted) {
          setState(() {
            _unreadCount = count;
          });
        }
      },
      onError: (error) {
        print('Error in unread count listener: $error');
      },
    );
  }

  @override
  void dispose() {
    _unreadSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.purpleAccent,
          title: Container(
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: TextField(
              readOnly: true,
              decoration: InputDecoration(
                hintText: 'Search...',
                border: InputBorder.none,
                prefixIcon: const Icon(Icons.search),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
              ),
              onTap: () {
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (context, animation, secondaryAnimation) => SearchPage(),
                    transitionsBuilder: (context, animation, secondaryAnimation, child) {
                      return FadeTransition(opacity: animation, child: child);
                    },
                    transitionDuration: const Duration(milliseconds: 300),
                  ),
                );
              },
            ),
          ),
          toolbarHeight: 80,
          actions: [
            Builder(
              builder: (context) => IconButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu),
              ),
            ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(icon: Icon(Icons.home), text: 'Home'),
              const Tab(icon: Icon(Icons.person), text: 'Profile'),
              Tab(
                icon: Stack(
                  children: [
                    const Icon(Icons.message),
                    if (_unreadCount > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: NotificationBadge(count: _unreadCount, size: 12),
                      ),
                  ],
                ),
                text: 'Messages',
              ),
            ],
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
          ),
        ),
        drawer: _buildDrawer(context),
        body: TabBarView(
          children: [
            HomePage(),
            MyProfilePage(userId: widget.user.uid),
            ChatListPage(),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(color: Colors.purpleAccent),
            accountName: Text(
              widget.user.displayName ?? 'User',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            accountEmail: Text(widget.user.email ?? ''),
            currentAccountPicture: CircleAvatar(
              backgroundImage: widget.user.photoURL != null
                  ? NetworkImage(widget.user.photoURL!)
                  : null,
              child: widget.user.photoURL == null
                  ? const Icon(Icons.person, size: 40)
                  : null,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('Home'),
            onTap: () {
              Navigator.pop(context);
              DefaultTabController.of(context)?.animateTo(0);
            },
          ),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile'),
            onTap: () {
              Navigator.pop(context);
              DefaultTabController.of(context)?.animateTo(1);
            },
          ),
          ListTile(
            leading: Stack(
              children: [
                const Icon(Icons.message),
                if (_unreadCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: NotificationBadge(count: _unreadCount, size: 12),
                  ),
              ],
            ),
            title: Row(
              children: [
                const Text('Messages'),
                const SizedBox(width: 8),
                if (_unreadCount > 0)
                  NotificationBadge(count: _unreadCount, size: 20),
              ],
            ),
            onTap: () {
              Navigator.pop(context);
              DefaultTabController.of(context)?.animateTo(2);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout', style: TextStyle(color: Colors.red)),
            onTap: () async {
              try {
                await FirebaseAuth.instance.signOut();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error signing out: $e')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}