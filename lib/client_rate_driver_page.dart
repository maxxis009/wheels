import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ClientRateDriverPage extends StatefulWidget {
  final String driverId;
  final String requestId;
  final String driverName;

  const ClientRateDriverPage({
    super.key,
    required this.driverId,
    required this.requestId,
    required this.driverName,
  });

  @override
  State<ClientRateDriverPage> createState() => _ClientRateDriverPageState();
}

class _ClientRateDriverPageState extends State<ClientRateDriverPage> {
  int selectedRating = 0;
  final TextEditingController commentController = TextEditingController();
  bool isSubmitting = false;

  @override
  void dispose() {
    commentController.dispose();
    super.dispose();
  }

  Widget buildStar(int index) {
    return IconButton(
      onPressed: () {
        setState(() {
          selectedRating = index;
        });
      },
      icon: Icon(
        index <= selectedRating ? Icons.star : Icons.star_border,
        color: Colors.amber,
        size: 40,
      ),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
    );
  }

  Future<void> submitReview() async {
    if (selectedRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a rating'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final currentUser = FirebaseAuth.instance.currentUser;

      if (currentUser == null) {
        throw Exception('User not logged in');
      }

      debugPrint("===== REVIEW DEBUG =====");
      debugPrint("Driver ID: ${widget.driverId}");
      debugPrint("Client ID: ${currentUser.uid}");
      debugPrint("Is Anonymous: ${currentUser.isAnonymous}");
      debugPrint("Request ID: ${widget.requestId}");
      debugPrint("Rating: $selectedRating");

      // ✅ Prevent reviewing yourself
      if (widget.driverId == currentUser.uid) {
        throw Exception("You cannot review yourself");
      }

      // ✅ Prevent duplicate reviews
      final existingReview = await FirebaseFirestore.instance
          .collection('reviews')
          .where('requestId', isEqualTo: widget.requestId)
          .limit(1)
          .get();

      if (existingReview.docs.isNotEmpty) {
        throw Exception("You already reviewed this request");
      }

      // ✅ Handle anonymous clients - NO DATABASE LOOKUP!
      String clientName = 'Guest';

      // Only try to fetch from users collection if NOT anonymous
      if (!currentUser.isAnonymous) {
        try {
          final clientDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();

          if (clientDoc.exists) {
            clientName = clientDoc.data()?['fullName'] ?? 'Guest';
          }
        } catch (e) {
          debugPrint("Client name fetch failed: $e");
        }
      } else {
        // For anonymous users, try to get name from the request
        final requestDoc = await FirebaseFirestore.instance
            .collection('requests')
            .doc(widget.requestId)
            .get();
        clientName = requestDoc.data()?['fullName'] ?? 'Guest';
      }

      // ✅ Save review (with timeout)
      await FirebaseFirestore.instance
          .collection('reviews')
          .add({
            'driverId': widget.driverId,
            'clientId': currentUser.uid,
            'clientName': clientName,
            'requestId': widget.requestId,
            'rating': selectedRating,
            'comment': commentController.text.trim(),
            'timestamp': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 10));

      // ✅ Mark request reviewed
      await FirebaseFirestore.instance
          .collection('requests')
          .doc(widget.requestId)
          .update({
            'hasReviewed': true,
            'reviewedAt': FieldValue.serverTimestamp(),
          });

      // ✅ Update rating
      await _updateDriverAverageRating();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Review submitted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      debugPrint("REVIEW ERROR: $e");

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  Future<void> _updateDriverAverageRating() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('reviews')
          .where('driverId', isEqualTo: widget.driverId)
          .get();

      if (snapshot.docs.isEmpty) return;

      double total = 0;

      for (var doc in snapshot.docs) {
        final rating = doc.data()['rating'];
        if (rating != null) {
          total += (rating as num).toDouble();
        }
      }

      final avg = total / snapshot.docs.length;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.driverId)
          .update({'averageRating': avg, 'totalReviews': snapshot.docs.length});
    } catch (e) {
      debugPrint("Rating update error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Rate Your Driver'),
        backgroundColor: Colors.deepPurple,
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        // ← ONLY THIS LINE ADDED
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Driver info card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Colors.deepPurple, Colors.purple],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.deepPurple.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.emoji_transportation,
                        color: Colors.deepPurple,
                        size: 50,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      widget.driverName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Was your driver helpful and professional?',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Rating stars card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Text(
                      'How would you rate this driver?',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        buildStar(1),
                        const SizedBox(width: 8),
                        buildStar(2),
                        const SizedBox(width: 8),
                        buildStar(3),
                        const SizedBox(width: 8),
                        buildStar(4),
                        const SizedBox(width: 8),
                        buildStar(5),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (selectedRating > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _getRatingText(selectedRating),
                          style: TextStyle(
                            color: Colors.deepPurple.shade300,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: commentController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'Share your experience (optional)',
                        hintText: 'What made this driver stand out?',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Submit button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 2,
                  ),
                  onPressed: isSubmitting ? null : submitReview,
                  child: isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Submit Review',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 12),

              // Skip button
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () {
                        Navigator.popUntil(context, (route) => route.isFirst);
                      },
                child: const Text(
                  'Skip',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getRatingText(int rating) {
    switch (rating) {
      case 1:
        return 'Poor - Needs improvement';
      case 2:
        return 'Fair - Could be better';
      case 3:
        return 'Good - Satisfactory service';
      case 4:
        return 'Very Good - Great service!';
      case 5:
        return 'Excellent - Outstanding driver!';
      default:
        return '';
    }
  }
}
