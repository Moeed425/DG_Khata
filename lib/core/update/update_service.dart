import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateInfo {
  final String version;   // e.g. 1.0.3
  final String apkUrl;    // GitHub release ki APK link
  final String notes;     // release notes
  final bool force;       // true = popup band nahi hoga
  UpdateInfo(this.version, this.apkUrl, this.notes, this.force);
}

class UpdateService {
  // GitHub workflow khud "owner/repo" bhar deta hai (--dart-define=GITHUB_REPO=...)
  // Repo PUBLIC honi chahiye (warna API 404 degi)
  static const repoFull = String.fromEnvironment('GITHUB_REPO');

  /// "1.2.10" > "1.2.9" sahi compare
  static int compareVersions(String a, String b) {
    List<int> parse(String v) => v
        .replaceFirst(RegExp(r'^v'), '')
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final x = parse(a), y = parse(b);
    for (var i = 0; i < 3; i++) {
      final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
      if (p != q) return p.compareTo(q);
    }
    return 0;
  }

  /// GitHub ki latest release check. null = update nahi / net nahi
  static Future<UpdateInfo?> check() async {
    if (repoFull.isEmpty) return null;
    try {
      final current = (await PackageInfo.fromPlatform()).version;
      final res = await http
          .get(Uri.parse('https://api.github.com/repos/$repoFull/releases/latest'),
              headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;

      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final latest = (json['tag_name'] as String).replaceFirst(RegExp(r'^v'), '');
      if (compareVersions(latest, current) <= 0) return null; // app already new

      final assets = (json['assets'] as List).cast<Map<String, dynamic>>();
      final apk = assets.firstWhere(
        (a) => (a['name'] as String).toLowerCase().endsWith('.apk'),
        orElse: () => <String, dynamic>{},
      );
      final url = (apk['browser_download_url'] as String?) ?? json['html_url'] as String;

      // Admin panel ki force_update setting (Supabase se sync ho kar Hive me aati hai)
      final box = Hive.box('settings');
      final adminForce = box.get('force_update', defaultValue: 'false') == 'true';
      final minVersion = box.get('app_version', defaultValue: '0.0.0') as String;
      final force = adminForce && compareVersions(current, minVersion) < 0;

      return UpdateInfo(latest, url, (json['body'] as String?) ?? '', force);
    } catch (_) {
      return null; // offline ya error: chupchap ignore
    }
  }

  /// Settings > Check Update ke liye: saaf wajah batata hai (kyun popup nahi aaya)
  static Future<String> diagnose() async {
    if (repoFull.isEmpty) return 'Is APK me GitHub repo set nahi hai (GITHUB_REPO khali). Build.yml se dobara build karein.';
    try {
      final current = (await PackageInfo.fromPlatform()).version;
      final res = await http
          .get(Uri.parse('https://api.github.com/repos/$repoFull/releases/latest'),
              headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 404) {
        return 'GitHub ($repoFull) par koi Release nahi mili. Release na bani ho ya repo Private ho.';
      }
      if (res.statusCode != 200) return 'GitHub ne error diya: ${res.statusCode}';
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final latest = (json['tag_name'] as String).replaceFirst(RegExp(r'^v'), '');
      final hasApk = (json['assets'] as List).any((a) => (a['name'] as String).toLowerCase().endsWith('.apk'));
      return 'Installed version: $current\nGitHub latest: $latest\n'
          '${compareVersions(latest, current) > 0 ? 'Update available hai.' : 'App pehle se latest hai.'}'
          '${hasApk ? '' : '\nWarning: Release me .apk file nahi hai.'}';
    } catch (_) {
      return 'Internet ya GitHub se connection nahi hua.';
    }
  }

  /// Home screen initState me call karo:  UpdateService.checkAndPrompt(context);
  static Future<void> checkAndPrompt(BuildContext context) async {
    final info = await check();
    if (info == null || !context.mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: !info.force,
      builder: (_) => PopScope(
        canPop: !info.force, // force update me back button band
        child: AlertDialog(
          title: const Text('Update Available'),
          content: Text('Naya version ${info.version} aa gaya hai.'
              '${info.notes.isEmpty ? '' : '\n\n${info.notes}'}'),
          actions: [
            if (!info.force)
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Baad me')),
            FilledButton(
              onPressed: () => launchUrl(Uri.parse(info.apkUrl), mode: LaunchMode.externalApplication),
              child: const Text('Update Karein'),
            ),
          ],
        ),
      ),
    );
  }
}
