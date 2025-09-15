import 'package:flutter/material.dart';

import '../components/userCard.dart';
import '../model/allUsers.dart';


class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: ListView.builder(
          itemCount: AllUsers.users.length,
            itemBuilder: (context, index) {
              return UserCard(
                user: AllUsers.users[index],
              );
              /*return UserCard(
                user: AllUsers.users[index],
              );*/
            },
        ),
      )
    );
  }
}
