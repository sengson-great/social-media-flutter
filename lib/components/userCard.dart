import 'package:flutter/material.dart';
import '../model/user.dart';

class UserCard extends StatefulWidget {
  final User user;

  UserCard({super.key, required this.user});

  @override
  State<UserCard> createState() => _UserCardState();
}

class _UserCardState extends State<UserCard> {
  bool isLiked = false;

  void _showComments(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(context).size.height * 0.75,
              color: Colors.white,
              child: Stack(
                children: [
                  ListView(
                    padding: EdgeInsets.all(16.0),
                    children: []
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.0),
                      color: Colors.white,
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: 'Add a comment...',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(30.0),
                                  borderSide: BorderSide.none,
                                ),
                                filled: true,
                                fillColor: Colors.grey[200],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.send, color: Colors.blue),
                            onPressed: () {
                              // Handle sending comment
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            ),
          ),
        );
      },
    );
  }
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(8.0),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.0),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            spreadRadius: 2,
            blurRadius: 5,
            offset: Offset(0, 3), // changes position of shadow
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundImage: NetworkImage(widget.user.profilePictureUrl),
              ),
              SizedBox(width: 10),
              Text(
                widget.user.name,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: 10),
          Text(
            widget.user.caption,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 10),
          Image.network(
            widget.user.postsUrl,
            fit: BoxFit.cover,
          ),
          SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: () {
                  setState(() {
                    isLiked = !isLiked;
                    if (isLiked) {
                      widget.user.likes++;
                    } else {
                      widget.user.likes--;
                    }
                  });
                },
                child: Row(
                  children: [
                    Icon(Icons.thumb_up, color: isLiked? Colors.blue : Colors.grey),
                    SizedBox(width: 5),
                    Text(widget.user.likes.toString()),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _showComments(context),
                child: Row(
                  children: [
                    Icon(Icons.comment, color: Colors.grey),
                    SizedBox(width: 5),
                    Text(widget.user.comments.toString()),
                  ],
                ),
              ),
              Row(
                children: [
                  Icon(Icons.share, color: Colors.green),
                  SizedBox(width: 5),
                  Text(widget.user.shares.toString()),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
