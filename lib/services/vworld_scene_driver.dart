import 'package:flutter/material.dart';

abstract interface class VWorldSceneDriver {
  Future<void> load(
    String html,
    void Function(String) message,
    VoidCallback failed,
  );
  Widget view();
  Future<void> update(Map<String, dynamic> state);
  Future<void> command(String name);
  Future<void> dispose();
}
