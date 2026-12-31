import 'package:flutter/material.dart';

/// Global messenger so background events (study timer finishing while another page is open) can show a message.
final GlobalKey<ScaffoldMessengerState> appMessengerKey = GlobalKey<ScaffoldMessengerState>();
