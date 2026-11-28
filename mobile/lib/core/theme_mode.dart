import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Mode de thème courant (suit le système par défaut).
final themeModeProvider = StateProvider<ThemeMode>((_) => ThemeMode.system);
