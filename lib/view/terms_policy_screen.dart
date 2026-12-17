import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:word_puzzle/view/game_selection_screen.dart';
import 'package:word_puzzle/widget/coin_service.dart';
import '../Widget/base_url.dart';
import '../Widget/bg_container.dart';

class TermsAndPolicyScreen extends StatefulWidget {
  final String policyType; // 'terms_conditions' or 'privacy_policy'
  final bool isRegistration;
  final Map<String, dynamic>? pendingRegistration;

  const TermsAndPolicyScreen({
    super.key,
    required this.policyType,
    this.isRegistration = false,
    this.pendingRegistration,
  });

  @override
  State<TermsAndPolicyScreen> createState() => _TermsAndPolicyScreenState();
}

class _TermsAndPolicyScreenState extends State<TermsAndPolicyScreen> {
  String? title;
  String? content;
  bool isLoading = true;
  bool hasError = false;
  bool canAccept = false;
  bool isSubmitting = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _fetchPolicy();
    _scrollController.addListener(_scrollListener);
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 50) {
      if (!canAccept) {
        setState(() {
          canAccept = true;
        });
      }
    }
  }

  void _checkScrollable() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_scrollController.hasClients) {
        if (!canAccept) setState(() => canAccept = true);
        return;
      }
      if (_scrollController.position.maxScrollExtent <= 50) {
        if (!canAccept) setState(() => canAccept = true);
      }
    });
  }

  Future<void> _fetchPolicy() async {
    setState(() {
      isLoading = true;
      hasError = false;
      canAccept = false;
    });

    try {
      final response = await http
          .get(Uri.parse('$LURL/api/policy/Wordix/${widget.policyType}'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body)['data'];
        if (data != null && data['content'] != null) {
          setState(() {
            title = data['title'] ??
                (widget.policyType == 'terms_conditions'
                    ? "Terms & Conditions"
                    : "Privacy Policy");
            content = data['content'];
            isLoading = false;
            hasError = false;
          });
          _checkScrollable();
        } else {
          _setError("Failed to load policy.");
        }
      } else {
        _setError("Failed to load policy.");
      }
    } catch (e) {
      _setError("Something went wrong.");
    }
  }

  void _setError(String message) {
    setState(() {
      isLoading = false;
      hasError = true;
      title = "Error";
      content = message;
      canAccept = true; // Enable Accept & Continue on error state
    });
  }

  Future<void> _handleAccept() async {
    if (!canAccept || isSubmitting) return;
    final prefs = await SharedPreferences.getInstance();
    if (widget.policyType == 'terms_conditions') {
      await prefs.setString('terms_policy_type', 'privacy_policy');
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => TermsAndPolicyScreen(
            policyType: 'privacy_policy',
            isRegistration: widget.isRegistration,
            pendingRegistration: widget.pendingRegistration,
          ),
        ),
      );
    } else {
      if (widget.pendingRegistration != null) {
        setState(() => isSubmitting = true);
        try {
          final uri = Uri.parse('$LURL/api/user/google');
          final response = await http.post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(widget.pendingRegistration),
          );
          if (response.statusCode == 200 || response.statusCode == 201) {
            final jsonResponse = jsonDecode(response.body);
            final token = jsonResponse['token'];
            final email =
                (widget.pendingRegistration!['email'] ?? '').toString();
            String? userId;
            if (jsonResponse['user'] != null) {
              userId = jsonResponse['user']['_id']?.toString() ??
                  jsonResponse['user']['registeredID']?.toString();
            } else if (jsonResponse['userId'] != null) {
              userId = jsonResponse['userId'].toString();
            }
            userId ??=
                (widget.pendingRegistration!['registeredID'] ?? '').toString();

            await prefs.setString('auth_token', token);
            await prefs.setString('email', email.trim().toLowerCase());
            if (userId.isNotEmpty) {
              await prefs.setString('user_id', userId);
            }
            await prefs.setBool('terms_accepted', true);
            await prefs.remove('terms_policy_type');

            if (mounted) {
              final coinProvider =
                  Provider.of<CoinProvider>(context, listen: false);
              await coinProvider.setCoins(0);
            }
            if (!mounted) return;
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (context) => const GameSelectionScreen(
                  coinadd: true,
                ),
              ),
              (Route<dynamic> route) => false,
            );
          } else if (response.statusCode == 409) {
            final errorMessage = jsonDecode(response.body)['message'] ??
                'User already registered. Please login.';
            Fluttertoast.showToast(msg: errorMessage);
          } else {
            Fluttertoast.showToast(
              msg:
                  "Registration failed (${response.statusCode}). Please try again.",
            );
          }
        } catch (e) {
          Fluttertoast.showToast(
              msg: "Something went wrong. Please try again.");
        } finally {
          if (mounted) setState(() => isSubmitting = false);
        }
        return;
      }

      await prefs.setBool('terms_accepted', true);
      await prefs.remove('terms_policy_type');
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => GameSelectionScreen(
            coinadd: widget.isRegistration,
          ),
        ),
        (Route<dynamic> route) => false,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bool isNarrow = size.width < 360;
    final bool isShort = size.height < 540;
    final bool hasDetails = !isLoading &&
        !hasError &&
        content != null &&
        content!.trim().isNotEmpty;
    final String defaultTitle = widget.policyType == 'terms_conditions'
        ? "Terms & Conditions"
        : "Privacy Policy";

    return PopScope(
      canPop: !widget.isRegistration,
      child: Scaffold(
        body: BackgroundContainer(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    // Title Header
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isNarrow ? 14.0 : 20.0,
                        vertical: isShort ? 10.0 : 16.0,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title ?? defaultTitle,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: isNarrow ? 20 : 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            shadows: const [
                              Shadow(
                                color: Colors.black54,
                                offset: Offset(0, 2),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),

                    // Main Content Card
                    if (hasDetails)
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          margin: EdgeInsets.symmetric(
                              horizontal: isNarrow ? 12 : 20),
                          padding: EdgeInsets.all(isNarrow ? 12 : 16),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3)),
                          ),
                          child: Scrollbar(
                            controller: _scrollController,
                            thumbVisibility: true,
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              physics: const BouncingScrollPhysics(),
                              child: Text(
                                content!,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isNarrow ? 13.5 : 15,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      // When no details (Loading or Error state), restrict width to max 300 and wrap content height
                      Expanded(
                        child: Center(
                          child: Container(
                            width: double.infinity,
                            constraints: const BoxConstraints(maxWidth: 300),
                            margin: EdgeInsets.symmetric(
                                horizontal: isNarrow ? 14 : 20),
                            padding: EdgeInsets.all(isNarrow ? 18 : 24),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isLoading) ...[
                                    const CircularProgressIndicator(
                                        color: Colors.white),
                                    const SizedBox(height: 16),
                                    Text(
                                      "Loading policy...",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: isNarrow ? 14 : 16,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ] else if (hasError) ...[
                                    const Icon(
                                      Icons.error_outline,
                                      color: Colors.orangeAccent,
                                      size: 48,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      content ?? "Failed to load policy.",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: isNarrow ? 14 : 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 16),
                                    OutlinedButton.icon(
                                      onPressed: _fetchPolicy,
                                      icon: const Icon(Icons.refresh,
                                          color: Colors.white),
                                      label: const Text(
                                        "Retry",
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        side: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.5)),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Optional Scroll Hint when details present & scroll needed
                    if (hasDetails && !canAccept)
                      Padding(
                        padding: EdgeInsets.only(
                          top: 8.0,
                          left: isNarrow ? 12 : 20,
                          right: isNarrow ? 12 : 20,
                        ),
                        child: const Text(
                          "Scroll down to enable Accept button",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),

                    // Bottom Button Padding & Action
                    Padding(
                      padding: EdgeInsets.all(isShort || isNarrow ? 14.0 : 20.0),
                      child: SizedBox(
                        width: double.infinity,
                        height: isShort ? 46 : 50,
                        child: ElevatedButton(
                          onPressed: (canAccept && !isSubmitting)
                              ? _handleAccept
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canAccept
                                ? const Color(0xFF4CAF50)
                                : Colors.grey.shade700,
                            disabledBackgroundColor:
                                Colors.grey.shade700.withValues(alpha: 0.6),
                            elevation: canAccept ? 4 : 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    "Accept & Continue",
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: isNarrow ? 16 : 18,
                                      fontWeight: FontWeight.bold,
                                      color: canAccept
                                          ? Colors.white
                                          : Colors.white54,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
