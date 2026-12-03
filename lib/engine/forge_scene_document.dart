import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A single timed block inside a `custom` Motion Forge scene document.
@immutable
class ForgeSceneBlock {
  const ForgeSceneBlock({
    required this.start,
    required this.end,
    required this.kind,
    this.effect,
    this.transition,
    this.camera,
    this.sfx,
    this.payload = const {},
  });

  static const Set<String> supportedKinds = {
    'tag',
    'title',
    'terminal',
    'diff',
    'code',
    'metric',
    'bars',
    'cta',
    'badge',
    'line-chart',
    'donut',
    'halftone-sphere',
    'iso-stack',
    'glass-card',
  };

  final double start;
  final double end;
  final String kind;
  final String? effect;
  final String? transition;
  final String? camera;
  final String? sfx;
  final Map<String, dynamic> payload;

  factory ForgeSceneBlock.fromJson(Map<String, dynamic> json) {
    final rawKind = (json['kind'] as String?)?.trim() ?? 'title';
    final kind = supportedKinds.contains(rawKind) ? rawKind : 'title';
    final rawPayload = json['payload'];
    final payload = rawPayload is Map
        ? Map<String, dynamic>.unmodifiable(Map<String, dynamic>.from(rawPayload))
        : const <String, dynamic>{};

    return ForgeSceneBlock(
      start: (json['start'] as num?)?.toDouble() ?? 0.0,
      end: (json['end'] as num?)?.toDouble() ?? 3.0,
      kind: kind,
      effect: _optionalString(json['effect']),
      transition: _optionalString(json['transition']),
      camera: _optionalString(json['camera']),
      sfx: _optionalString(json['sfx']),
      payload: payload,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'start': start,
      'end': end,
      'kind': kind,
      if (effect != null) 'effect': effect,
      if (transition != null) 'transition': transition,
      if (camera != null) 'camera': camera,
      if (sfx != null) 'sfx': sfx,
      'payload': payload,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ForgeSceneBlock &&
        other.start == start &&
        other.end == end &&
        other.kind == kind &&
        other.effect == effect &&
        other.transition == transition &&
        other.camera == camera &&
        other.sfx == sfx &&
        _deepEquals(other.payload, payload);
  }

  @override
  int get hashCode => Object.hash(
        start,
        end,
        kind,
        effect,
        transition,
        camera,
        sfx,
        _deepHash(payload),
      );
}

/// Declarative scene contract for `motion-forge.scene.json`.
@immutable
class ForgeSceneDocument {
  const ForgeSceneDocument({
    required this.template,
    this.palette,
    this.format,
    this.duration,
    this.data = const {},
    this.blocks = const [],
  });

  static const Set<String> supportedTemplates = {
    'benchmark',
    'commit',
    'bug-hunt',
    'stack-compare',
    'deploy',
    'brand-anchor',
    'bento-hub',
    'app-flow',
    'saas-tour',
    'kinetic-cube',
    'iso-edge',
    'halftone-reel',
    'custom',
  };

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  final String template;
  final String? palette;
  final String? format;
  final double? duration;
  final Map<String, dynamic> data;
  final List<ForgeSceneBlock> blocks;

  factory ForgeSceneDocument.fromJson(Map<String, dynamic> json) {
    final rawTemplate = (json['template'] as String?)?.trim() ?? 'benchmark';
    final template =
        supportedTemplates.contains(rawTemplate) ? rawTemplate : 'benchmark';

    final rawData = json['data'];
    final data = rawData is Map
        ? Map<String, dynamic>.unmodifiable(Map<String, dynamic>.from(rawData))
        : const <String, dynamic>{};

    final rawBlocks = json['blocks'];
    final blocks = <ForgeSceneBlock>[];
    if (rawBlocks is List) {
      for (final item in rawBlocks) {
        if (item is Map) {
          blocks.add(ForgeSceneBlock.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    return ForgeSceneDocument(
      template: template,
      palette: _optionalString(json['palette']),
      format: _optionalString(json['format']),
      duration: (json['duration'] as num?)?.toDouble(),
      data: data,
      blocks: List<ForgeSceneBlock>.unmodifiable(blocks),
    );
  }

  /// Parses a JSON string representing `motion-forge.scene.json`.
  factory ForgeSceneDocument.fromJsonString(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('scene JSON must be a JSON object');
    }
    return ForgeSceneDocument.fromJson(decoded);
  }

  Map<String, dynamic> toJson() {
    return {
      'template': template,
      if (palette != null) 'palette': palette,
      if (format != null) 'format': format,
      if (duration != null) 'duration': duration,
      'data': data,
      if (blocks.isNotEmpty) 'blocks': blocks.map((b) => b.toJson()).toList(),
    };
  }

  /// Serializes the document using 2-space indented JSON.
  String toJsonString() => '${_prettyEncoder.convert(toJson())}\n';

  /// Returns a ready-to-edit default [ForgeSceneDocument] for [templateId].
  factory ForgeSceneDocument.forTemplate(
    String templateId, {
    String? format = 'vertical',
  }) {
    switch (templateId.trim()) {
      case 'benchmark':
        return ForgeSceneDocument(
          template: 'benchmark',
          palette: 'fosforo',
          format: format,
          duration: 13.0,
          data: const {
            'tag': '[ 01 / PERFORMANCE ]',
            'command': r'$ npx bench --endpoint /orders',
            'errorLabel': 'p99 840ms',
            'diffTitle': 'orders.repository.ts',
            'diffMinus': [
              'const items = await db.query("SELECT * FROM orders");',
              'return items.filter(o => o.status === "open");',
            ],
            'diffPlus': [
              'return db.query(',
              '  "SELECT id, total FROM orders WHERE status = \$1 LIMIT 50"',
              ');',
            ],
            'beforeMs': 840,
            'afterMs': 38,
            'deltaLabel': '-95%',
            'bars': [
              {'label': 'Antes (full scan)', 'value': 840, 'valueText': '840ms'},
              {'label': 'Depois (index)', 'value': 38, 'valueText': '38ms'},
            ],
            'cta': '> salve para o próximo refactor_',
          },
        );
      case 'commit':
        return ForgeSceneDocument(
          template: 'commit',
          palette: 'papel-tecnico',
          format: format,
          duration: 14.0,
          data: const {
            'tag': '[ 02 / GIT WORKFLOW ]',
            'title': '3 comandos que salvam\nseu git',
            'steps': [
              {
                'num': '01',
                'command': 'git switch -c fix/auth',
                'desc': 'Isola a correção sem sujar a main.',
              },
              {
                'num': '02',
                'command': 'git add -p',
                'desc': 'Revisa cada hunk antes de commitar.',
              },
              {
                'num': '03',
                'command': 'git rebase -i HEAD~3',
                'desc': 'Entrega um histórico limpo pro review.',
              },
            ],
            'summaryTitle': 'Checklist antes do push',
          },
        );
      case 'bug-hunt':
        return ForgeSceneDocument(
          template: 'bug-hunt',
          palette: 'ambar',
          format: format,
          duration: 12.0,
          data: const {
            'tag': '[ 03 / BUG HUNT ]',
            'headline': 'ERROR',
            'codeLines': [
              'async function calcTotal(cart) {',
              '  const items = cart.items;',
              '  const coupon = cart.coupon;',
              '  const base = sum(items);',
              '  const off = coupon.percent;',
              '  return base - (base * off);',
              '}',
              '// TypeError at line 5',
            ],
            'focusLine': 5,
            'bugBadge': '[ null ref ]',
            'fixedLine': '  const off = coupon?.percent ?? 0;',
            'testsBadge': '✓ 12 passed',
            'closing': 'Bug resolvido em 1 linha.',
          },
        );
      case 'stack-compare':
        return ForgeSceneDocument(
          template: 'stack-compare',
          palette: 'ciano',
          format: format,
          duration: 13.0,
          data: const {
            'tag': '[ 04 / STACK COMPARE ]',
            'leftName': 'REST',
            'rightName': 'gRPC',
            'winner': 'right',
            'criteria': [
              {'label': 'Latência', 'a': 42, 'b': 94, 'unit': 'pts'},
              {'label': 'Payload', 'a': 48, 'b': 91, 'unit': 'pts'},
              {'label': 'Contrato', 'a': 65, 'b': 96, 'unit': 'pts'},
              {'label': 'Browser', 'a': 95, 'b': 52, 'unit': 'pts'},
            ],
            'recommendation': 'Use B quando latência e contrato importam',
            'cta': '[ salve pra comparar depois ]',
          },
        );
      case 'deploy':
        return ForgeSceneDocument(
          template: 'deploy',
          palette: 'fosforo',
          format: format,
          duration: 12.0,
          data: const {
            'tag': '[ 05 / RELEASE ]',
            'versionMajor': 2,
            'versionMinor': 0,
            'changelog': [
              'motor nativo Canvas + PictureRecorder',
              'exportação MP4 via pipe rawRgba',
              'sintetizador SFX PCM 16-bit',
              '4 paletas técnicas + grade Reels',
            ],
            'deployLogs': [
              '[build] compiling engine...',
              '[test]  18/18 specs green',
              '[pack]  verifying checksum',
              '[edge]  promoting release v2.0',
            ],
            'status': 'DEPLOYED',
            'cta': '> npm i motion-forge@2.0_',
          },
        );
      case 'brand-anchor':
        return ForgeSceneDocument(
          template: 'brand-anchor',
          palette: 'monocromo',
          format: format,
          duration: 10.0,
          data: const {
            'brand': 'coreAI',
            'monogram': 'C',
            'tagline': 'design beyond imagination',
            'url': 'www.core.ai.io',
            'headline': 'Turn every\nsignal into\naction.',
            'steps': ['choose_template', 'setup_scene', 'generate_3d_object...'],
            'verbs': ['Create', 'Animate', 'Run'],
            'cta': 'Start free ->',
          },
        );
      case 'bento-hub':
        return ForgeSceneDocument(
          template: 'bento-hub',
          palette: 'fogo-editorial',
          format: format,
          duration: 13.0,
          data: const {
            'brand': 'AURA PAY',
            'headline': 'Modern Tools\nfor Modern\nFinance',
            'kpiValue': '\$2,463.48',
            'kpiDelta': '↗ 1.34% this month',
            'tooltipValue': '\$854.32',
            'tooltipBadge': '↗ 1.32%',
            'tooltipSub': 'for April 2026',
            'feedItems': [
              {'title': 'Cloud Cluster', 'sub': 'Today, 09:42', 'value': '-\$59.99'},
              {'title': 'Stripe Payout', 'sub': 'Today, 08:15', 'value': '\$187.50'},
              {'title': 'API Credits', 'sub': 'Jun 28, 10:22', 'value': '\$24.00'},
            ],
            'cta': 'Learn More →',
          },
        );
      case 'app-flow':
        return ForgeSceneDocument(
          template: 'app-flow',
          palette: 'estudio-claro',
          format: format,
          duration: 12.0,
          data: const {
            'appName': 'Checking',
            'balanceLabel': 'Balance',
            'balanceValue': '\$2,879.60',
            'actionTitle': 'Add Funds',
            'amountValue': '\$3,231.00',
            'sliderLabel': 'Slide to confirm',
            'successTitle': 'Deposit successful',
            'successSub': 'Added to Checking ***2344',
          },
        );
      case 'saas-tour':
        return ForgeSceneDocument(
          template: 'saas-tour',
          palette: 'estudio-claro',
          format: format,
          duration: 15.0,
          data: const {
            'productName': 'MindBridge',
            'greeting': 'Hello, Workspace!',
            'kpi1Label': 'Spend MTD',
            'kpi1Value': '\$94.76',
            'kpi2Label': 'Requests',
            'kpi2Value': '1.89M',
            'chartTitle': 'Requests over time',
            'chatPrompt': 'What is the latest latency spike?',
            'chatReply': 'P95 dropped 42% after edge caching.',
            'cta': 'Explore Dashboard →',
          },
        );
      case 'kinetic-cube':
        return ForgeSceneDocument(
          template: 'kinetic-cube',
          palette: 'acido',
          format: format,
          duration: 9.0,
          data: const {
            'wordmark': 'FORGE',
            'monogram': 'F',
            'subtitle': 'KINETIC\nSYSTEMS',
            'editorialCopy':
                'A MODULAR MOTION LANGUAGE BUILT FOR HIGH-CONTRAST 3D STORYTELLING.',
            'chips': ['3D', 'GRID', 'SPRING'],
            'cta': 'MOTION FORGE',
          },
        );
      case 'iso-edge':
        return ForgeSceneDocument(
          template: 'iso-edge',
          palette: 'fosforo',
          format: format,
          duration: 14.0,
          data: const {
            'headline': 'Build software that works at the edge',
            'highlightWord': 'edge',
            'manifesto':
                '75% of real-time data is created at the edge. Process it locally with zero cloud latency.',
            'layers': ['Titanium Shell', 'Edge Engine', 'Sensor Array', 'Local Vault'],
            'command': r'$ edge-node start --mesh',
            'output': '✓ 4 peers synced · 0.8ms p99',
            'closing': 'Think Local-First.',
            'cta': 'Deploy Now →',
          },
        );
      case 'halftone-reel':
        return ForgeSceneDocument(
          template: 'halftone-reel',
          palette: 'monocromo',
          format: format,
          duration: 14.0,
          data: const {
            'openingLabel': '01 // SINGULARITY',
            'chapter1': '02 // SIGNAL FIELD',
            'chapter2': '03 // ORBITAL MESH',
            'chapter3': '04 // PROTOCOL',
            'browserUrl': 'http://mesh.local/v1',
            'closingLabel': 'THE NEXT LAYER.',
            'cta': 'MOTION FORGE',
          },
        );
      case 'custom':
      default:
        return ForgeSceneDocument(
          template: 'custom',
          palette: 'fosforo',
          format: format,
          duration: 8.0,
          data: const {
            'tag': '[ CUSTOM SCENE ]',
          },
          blocks: const [
            ForgeSceneBlock(
              start: 0.0,
              end: 8.0,
              kind: 'tag',
              effect: 'wipe',
              sfx: 'relay-tick',
              payload: {'label': '[ CUSTOM / FORGE ]', 'row': 0.2},
            ),
            ForgeSceneBlock(
              start: 0.3,
              end: 4.2,
              kind: 'title',
              effect: 'maskReveal',
              camera: 'snap-zoom',
              payload: {
                'text': 'Pipeline nativo\nem Dart puro',
                'row': 1.3,
              },
            ),
            ForgeSceneBlock(
              start: 1.0,
              end: 4.5,
              kind: 'terminal',
              effect: 'typewriter',
              sfx: 'key-click',
              payload: {
                'command': r'$ forge render --mode final',
                'output': 'Motion Forge native engine ready',
                'row': 4.0,
              },
            ),
            ForgeSceneBlock(
              start: 4.0,
              end: 4.6,
              kind: 'badge',
              transition: 'scan-wipe',
              payload: {'label': 'ZERO GLOW', 'row': 6.5},
            ),
            ForgeSceneBlock(
              start: 4.4,
              end: 8.0,
              kind: 'metric',
              effect: 'odometer',
              sfx: 'terminal-beep',
              payload: {
                'label': 'LATÊNCIA',
                'from': 420,
                'to': 24,
                'suffix': 'ms',
                'row': 2.2,
              },
            ),
            ForgeSceneBlock(
              start: 5.2,
              end: 8.0,
              kind: 'cta',
              effect: 'typewriter',
              payload: {'text': '> pronto para exportar_', 'row': 8.5},
            ),
          ],
        );
    }
  }

  ForgeSceneDocument copyWith({
    String? template,
    String? palette,
    String? format,
    double? duration,
    Map<String, dynamic>? data,
    List<ForgeSceneBlock>? blocks,
  }) {
    return ForgeSceneDocument(
      template: template ?? this.template,
      palette: palette ?? this.palette,
      format: format ?? this.format,
      duration: duration ?? this.duration,
      data: data ?? this.data,
      blocks: blocks ?? this.blocks,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ForgeSceneDocument &&
        other.template == template &&
        other.palette == palette &&
        other.format == format &&
        other.duration == duration &&
        _deepEquals(other.data, data) &&
        listEquals(other.blocks, blocks);
  }

  @override
  int get hashCode => Object.hash(
        template,
        palette,
        format,
        duration,
        _deepHash(data),
        Object.hashAll(blocks),
      );
}

bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key)) return false;
      if (!_deepEquals(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

int _deepHash(Object? value) {
  if (value is Map) {
    return Object.hashAllUnordered(
      value.entries.map((e) => Object.hash(e.key, _deepHash(e.value))),
    );
  }
  if (value is List) {
    return Object.hashAll(value.map(_deepHash));
  }
  return value.hashCode;
}

String? _optionalString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}
