import 'package:flutter/material.dart';
import '../utils/initialize_firestore.dart';

class InitializePostsScreen extends StatefulWidget {
  const InitializePostsScreen({super.key});

  @override
  State<InitializePostsScreen> createState() => _InitializePostsScreenState();
}

class _InitializePostsScreenState extends State<InitializePostsScreen> {
  bool _isInitializing = false;
  String _status = '';

  Future<void> _initializePosts() async {
    setState(() {
      _isInitializing = true;
      _status = 'Checking database...';
    });

    try {
      // Check if posts collection exists
      final exists = await FirestoreInitializer.postsCollectionExists();

      if (!exists) {
        setState(() => _status = 'Creating posts collection...');
        await FirestoreInitializer.initializePosts();
        setState(() => _status = 'Posts collection created successfully!');
      } else {
        setState(() => _status = 'Posts collection already exists.');
      }
    } catch (e) {
      setState(() => _status = 'Error: $e');
    } finally {
      setState(() => _isInitializing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Initialize Posts'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.post_add,
              size: 100,
              color: Colors.blue,
            ),
            const SizedBox(height: 20),
            const Text(
              'Posts Collection Setup',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'This will create the posts collection in Firestore with sample data.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 30),

            if (_status.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _status,
                  textAlign: TextAlign.center,
                ),
              ),

            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: _isInitializing ? null : _initializePosts,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
              ),
              child: _isInitializing
                  ? const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(width: 10),
                  Text('Initializing...'),
                ],
              )
                  : const Text('Initialize Posts Collection'),
            ),

            const SizedBox(height: 20),

            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Skip for now'),
            ),
          ],
        ),
      ),
    );
  }
}